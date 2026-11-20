import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:glmap/glmap.dart';
import 'package:glroute/glroute.dart';

import 'common.dart';

const _routeColor = Color(0xFF14B464);

/// A route along [sampleLine] with one turn, built without a routing engine.
GLRoute buildSampleRoute() {
  List<GLMapPoint> line(Iterable<GLMapGeoPoint> points) => [
    for (final point in points) GLMapPoint.fromGeoPoint(point),
  ];
  final builder = GLRouteBuilder()
    ..setLanguage('en')
    ..addTargetPoint(GLRoutePoint(sampleLine.first))
    ..addTargetPoint(GLRoutePoint(sampleLine.last))
    ..addManeuver(
      GLManeuverType.continueManeuver,
      line(sampleLine.sublist(0, 3)),
    )
    ..setManeuverShortInstruction('Continue to the crossing')
    ..setManeuverTime(120)
    ..addManeuver(GLManeuverType.right, line(sampleLine.sublist(2)))
    ..setManeuverShortInstruction('Turn right toward the finish')
    ..setManeuverTime(140)
    ..addManeuver(GLManeuverType.destination, line([sampleLine.last]))
    ..setManeuverShortInstruction('Arrive at destination');
  try {
    return builder.build() ?? (throw StateError('Cannot build the route'));
  } finally {
    builder.dispose();
  }
}

class RouteBuildingDemo extends StatefulWidget {
  const RouteBuildingDemo({super.key});
  @override
  State<RouteBuildingDemo> createState() => _RouteBuildingDemoState();
}

class _RouteBuildingDemoState extends MapDemoState<RouteBuildingDemo> {
  GLMapImage? startPin, endPin;
  late final track = own(GLMapTrack(4));
  late final style = own(GLMapVectorStyle.createStyle('{width:8pt;}'));
  GLMapTrackData? data;

  GLMapGeoPoint start = sampleLine.first, end = sampleLine.last;
  GLRouteMode mode = GLRouteMode.auto;
  bool offline = false;
  GLRouteRequest? request;
  GLRoute? route;
  int generation = 0;
  @override
  String get title => 'Route Building';
  @override
  String get api => 'GLRouteRequest · online/offline · travel mode';
  @override
  Future<void> ready(GLMapController controller) async {
    final pin = own(await pinImage());
    startPin = own(centeredImage(pin))
      ..position = GLMapPoint.fromGeoPoint(start);
    endPin = own(centeredImage(pin))..position = GLMapPoint.fromGeoPoint(end);
    controller
      ..add(startPin!)
      ..add(endPin!)
      ..add(track);
    message('Tap for destination · long press for start');
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    end = tap.geoPoint;
    endPin?.position = GLMapPoint.fromGeoPoint(end);
  }

  @override
  Future<void> longPressed(GLMapGestureEvent press) async {
    start = press.geoPoint;
    startPin?.position = GLMapPoint.fromGeoPoint(start);
  }

  Future<void> calculate() async {
    final token = ++generation;
    request?.dispose();
    request = null;
    final config = offline
        ? await rootBundle.loadString('assets/valhalla.json')
        : null;
    if (!mounted || token != generation) return;
    final pending = request = GLRouteRequest()
      ..addPoint(GLRoutePoint(start))
      ..addPoint(GLRoutePoint(end))
      ..setModeWithDefaultOptions(mode);
    final next = config == null
        ? await pending.startOnline()
        : await pending.startOffline(config);
    if (!mounted || token != generation) {
      next.dispose();
      return;
    }
    final points = next.trackData(_routeColor);
    track.setData(points, style);
    data?.dispose();
    data = points;
    route?.dispose();
    route = next;
    fit(points.bbox);
    message(
      '${(next.length / 1000).toStringAsFixed(2)} km · ${(next.duration / 60).toStringAsFixed(0)} min',
    );
  }

  @override
  Widget controls() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: DropdownButton<GLRouteMode>(
              value: mode,
              isExpanded: true,
              items: [
                for (final m in GLRouteMode.values)
                  DropdownMenuItem(value: m, child: Text(m.name)),
              ],
              onChanged: (v) => setState(() => mode = v!),
            ),
          ),
          const Text('Offline'),
          Switch(value: offline, onChanged: (v) => setState(() => offline = v)),
        ],
      ),
      Wrap(
        spacing: 8,
        children: [
          button('Build route', calculate),
          OutlinedButton(
            onPressed: request == null ? null : () => request!.cancel(),
            child: const Text('Cancel'),
          ),
        ],
      ),
      if (offline)
        const Text(
          'Download navigation data for this region first.',
          style: TextStyle(fontSize: 12),
        ),
    ],
  );
  @override
  void dispose() {
    generation++;
    request?.dispose();
    data?.dispose();
    route?.dispose();
    super.dispose();
  }
}

class TurnByTurnDemo extends StatefulWidget {
  const TurnByTurnDemo({super.key});
  @override
  State<TurnByTurnDemo> createState() => _TurnByTurnDemoState();
}

class _TurnByTurnDemoState extends MapDemoState<TurnByTurnDemo> {
  late final track = own(GLMapTrack(4))..progressColor = Colors.grey;
  late final style = own(GLMapVectorStyle.createStyle('{width:8pt;}'));
  GLMapTrackData? data;
  GLMapImage? positionImage;

  GLRoute? route;
  GLRouteTracker? tracker;
  GLRouteRequest? request;
  StreamSubscription<Position>? gps;
  GLMapBitmap? pin;
  GLMapGeoPoint current = sampleLine.first;

  /// The line of the route as packed x, y pairs, for the replay.
  Float64List path = Float64List(0);
  int replayIndex = 0, generation = 0;

  /// What the tracker said about the last position: the instruction and the distances.
  (String, String)? navigation;
  @override
  String get title => 'Turn-by-Turn Navigation';
  @override
  String get api => 'GLRouteTracker · maneuvers · route progress';
  @override
  Future<void> ready(GLMapController controller) async {
    pin = own(await pinImage(Colors.teal));
    controller.add(track);
    await sampleRoute();
  }

  void install(GLRoute next) {
    // A tracker goes before its route.
    tracker?.dispose();
    tracker = GLRouteTracker(next);
    final points = next.trackData(_routeColor);
    track
      ..setData(points, style)
      ..progressIndex = 0;
    data?.dispose();
    data = points;
    path = next.points();
    replayIndex = 0;
    navigation = null;
    route?.dispose();
    route = next;
    fit(points.bbox);
  }

  Future<void> sampleRoute() async {
    generation++;
    request?.dispose();
    request = null;
    // A custom route makes the tracker reproducible without a network request.
    install(buildSampleRoute());
    message('Sample route · Next position replays its geometry');
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    final token = ++generation;
    request?.dispose();
    final pending = request = GLRouteRequest()
      ..addPoint(GLRoutePoint(current))
      ..addPoint(GLRoutePoint(tap.geoPoint));
    final next = await pending.startOnline();
    if (!mounted || token != generation) {
      next.dispose();
      return;
    }
    install(next);
    message('Route ready · use GPS or replay positions');
  }

  void update(GLMapGeoPoint point, {double bearing = double.nan}) {
    final following = tracker;
    if (following == null) return;
    current = point;
    final maneuver = following.updateLocation(point, userBearing: bearing);
    final onRoute = following.onRoute;
    final position = onRoute
        ? following.locationOnRoute
        : GLMapPoint.fromGeoPoint(point);
    var marker = positionImage;
    if (marker == null) {
      marker = positionImage = own(centeredImage(pin!, drawOrder: 5))
        ..position = position;
      map!.add(marker);
    }
    track.progressIndex = following.progressIndex;
    map!.animate((animation) {
      animation.duration = 0.5;
      marker!.position = position;
      map!
        ..mapCenter = position
        ..mapZoom = 15;
    });
    navigation = (
      maneuver?.shortInstruction ?? '',
      '${following.distanceToNextManeuver.toStringAsFixed(0)} m to maneuver · '
          '${following.remainingDistance.toStringAsFixed(0)} m remaining',
    );
    message(onRoute ? 'On route' : 'Off route');
  }

  Future<void> nextPosition() async {
    if (path.isEmpty) return;
    if (replayIndex >= path.length) replayIndex = 0;
    final point = GLMapPoint(path[replayIndex], path[replayIndex + 1]);
    replayIndex += 2;
    update(point.toGeoPoint());
  }

  Future<void> useGps() async {
    await gps?.cancel();
    final positions = await foregroundPositions();
    if (!mounted) return;
    gps = positions.listen(
      (p) => run(
        () async =>
            update(GLMapGeoPoint(p.latitude, p.longitude), bearing: p.heading),
      ),
      onError: (Object error) => message(describeError(error)),
    );
    message('GPS active · tap map to choose destination');
  }

  @override
  Widget controls() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (navigation case (final instruction, final distances)) ...[
        Text(instruction, style: Theme.of(context).textTheme.titleMedium),
        Text(distances),
      ],
      Wrap(
        spacing: 8,
        children: [
          button('Next position', nextPosition),
          button('Use GPS', useGps),
          button('Sample route', sampleRoute),
          button('Stop GPS', () async {
            await gps?.cancel();
            gps = null;
            message('GPS stopped');
          }),
        ],
      ),
    ],
  );
  @override
  void dispose() {
    generation++;
    gps?.cancel();
    request?.dispose();
    tracker?.dispose();
    data?.dispose();
    route?.dispose();
    super.dispose();
  }
}
