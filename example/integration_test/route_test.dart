import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:glroute/glroute.dart';
import 'package:integration_test/integration_test.dart';

import 'support.dart';

const _wait = Duration(seconds: 30);
const _line = [
  GLMapGeoPoint(42.428, 19.246),
  GLMapGeoPoint(42.432, 19.249),
  GLMapGeoPoint(42.433, 19.254),
  GLMapGeoPoint(42.438, 19.258),
  GLMapGeoPoint(42.440, 19.269),
];

/// A branch that leaves [_line] at its third point.
const _branch = [
  GLMapGeoPoint(42.433, 19.254),
  GLMapGeoPoint(42.430, 19.262),
  GLMapGeoPoint(42.427, 19.270),
];

List<GLMapPoint> _points(Iterable<GLMapGeoPoint> points) => [
  for (final point in points) GLMapPoint.fromGeoPoint(point),
];

double _length(List<GLMapGeoPoint> points) =>
    [for (var n = 1; n < points.length; n++) points[n - 1].distance(points[n])]
        .fold(0, (sum, part) => sum + part);

/// The route points are whole map units, so they match within one unit.
Matcher _near(GLMapPoint point) => isA<GLMapPoint>()
    .having((p) => p.x, 'x', closeTo(point.x, 1))
    .having((p) => p.y, 'y', closeTo(point.y, 1));

/// Packed points that went through JSON, which keeps six decimals of a degree.
Matcher _nearAll(Float64List points) => pairwiseCompare<double, double>(
  points,
  (expected, actual) => (expected - actual).abs() <= 4,
  'within 4 map units of',
);

/// A start along the first three points of [_line], then a right turn along [tail], then the arrival.
GLRoute _route({List<GLMapGeoPoint>? tail, String language = 'en'}) {
  tail ??= _line.sublist(2);
  final builder = GLRouteBuilder()
    ..setLanguage(language)
    ..addTargetPoint(GLRoutePoint(_line.first, heading: 30))
    ..addTargetPoint(
      GLRoutePoint(tail.last, type: GLRoutePointType.breakThrough),
    )
    ..addManeuver(GLManeuverType.start, _points(_line.sublist(0, 3)))
    ..setManeuverShortInstruction('Head north')
    ..setManeuverTransitionInstruction('Head north on Main Street.')
    ..setManeuverVerbalPreTransitionInstruction('Head north for 600 meters.')
    ..setManeuverVerbalTransitionInstruction('Head north.')
    ..setManeuverVerbalPostTransitionInstruction('Continue for 600 meters.')
    ..setManeuverTime(120)
    ..addManeuver(GLManeuverType.right, _points(tail))
    ..setManeuverShortInstruction('Turn right')
    ..setManeuverTime(140)
    ..addLane({GLRouteTurnLane.left, GLRouteTurnLane.through})
    ..addLane(
      {GLRouteTurnLane.through, GLRouteTurnLane.right},
      valid: {GLRouteTurnLane.right},
      active: {GLRouteTurnLane.right},
    )
    ..addManeuver(GLManeuverType.destination, _points([tail.last]))
    ..setManeuverShortInstruction('Arrive');
  final route = builder.build();
  builder.dispose();
  return route!;
}

Future<GLMapException> _failure(Future<Object?> pending) async {
  try {
    await pending.timeout(_wait);
  } on GLMapException catch (error) {
    return error;
  }
  throw TestFailure('The call did not fail');
}

// The costing options with a value of its own in every member, and their form in a request.

Map<String, Object> _penalties(
  CostingOptionsPenalties options,
  double Function() v,
) => {
  'maneuver_penalty': options.maneuverPenalty = v(),
  'gate_cost': options.gateCost = v(),
  'gate_penalty': options.gatePenalty = v(),
  'country_crossing_cost': options.countryCrossingCost = v(),
  'country_crossing_penalty': options.countryCrossingPenalty = v(),
  'service_penalty': options.servicePenalty = v(),
};

Map<String, Object> _road(CostingOptionsRoad options, double Function() v) => {
  ..._penalties(options.penalties, v),
  'private_access_penalty': options.privateAccessPenalty = v(),
  'toll_booth_cost': options.tollBoothCost = v(),
  'toll_booth_penalty': options.tollBoothPenalty = v(),
  'ferry_cost': options.ferryCost = v(),
  'use_ferry': options.useFerry = v(),
  'use_highways': options.useHighways = v(),
  'use_tolls': options.useTolls = v(),
  'use_living_streets': options.useLivingStreets = v(),
  'use_tracks': options.useTracks = v(),
  'service_factor': options.serviceFactor = v(),
  'shortest': options.shortest = true,
  'top_speed': options.topSpeed = v(),
  'fixed_speed': options.fixedSpeed = v(),
  'ignore_closures': options.ignoreClosures = true,
  'closure_factor': options.closureFactor = v(),
};

Map<String, Object> _vehicle(
  CostingOptionsVehicle options,
  double Function() v,
) => {
  'height': options.height = v(),
  'width': options.width = v(),
  'exclude_unpaved': options.excludeUnpaved = true,
  'exclude_cash_only_tolls': options.excludeCashOnlyTolls = true,
  'include_hov2': options.includeHov2 = true,
  'include_hov3': options.includeHov3 = true,
  'include_hot': options.includeHot = true,
};

Map<String, Object> _auto(CostingOptionsAuto options, double Function() v) => {
  ..._road(options.road, v),
  ..._vehicle(options.vehicle, v),
};

Map<String, Object> _truck(CostingOptionsTruck options, double Function() v) =>
    {
      ..._road(options.road, v),
      ..._vehicle(options.vehicle, v),
      'length': options.length = v(),
      'weight': options.weight = v(),
      'axle_load': options.axleLoad = v(),
      'axle_count': options.axleCount = v(),
      'hazmat': options.hazmat = true,
    };

Map<String, Object> _bicycle(
  CostingOptionsBicycle options,
  double Function() v,
) {
  options.bicycleType = GLRouteBikeType.mountain;
  return {
    ..._penalties(options.penalties, v),
    'bicycle_type': 'Mountain',
    'cycling_speed': options.cyclingSpeed = v(),
    'use_roads': options.useRoads = v(),
    'use_hills': options.useHills = v(),
    'use_ferry': options.useFerry = v(),
    'use_living_streets': options.useLivingStreets = v(),
    'avoid_bad_surfaces': options.avoidBadSurfaces = v(),
    'bss_return_cost': options.bssReturnCost = v(),
    'bss_return_penalty': options.bssReturnPenalty = v(),
    'shortest': options.shortest = true,
  };
}

Map<String, Object> _motorScooter(
  CostingOptionsMotorScooter options,
  double Function() v,
) {
  // The scooter's own top speed follows the road one and replaces it.
  final road = _road(options.road, v);
  return {
    ...road,
    'top_speed': options.topSpeed = v(),
    'use_primary': options.usePrimary = v(),
    'use_hills': options.useHills = v(),
    'shortest': options.shortest = true,
  };
}

Map<String, Object> _motorcycle(
  CostingOptionsMotorcycle options,
  double Function() v,
) {
  final road = _road(options.road, v);
  return {
    ...road,
    'use_trails': options.useTrails = v(),
    'shortest': options.shortest = true,
  };
}

Map<String, Object> _pedestrian(
  CostingOptionsPedestrian options,
  double Function() v,
) {
  options.type = GLRoutePedestrianType.wheelchair;
  return {
    'type': 'wheelchair',
    'walking_speed': options.walkingSpeed = v(),
    'walkway_factor': options.walkwayFactor = v(),
    'sidewalk_factor': options.sidewalkFactor = v(),
    'alley_factor': options.alleyFactor = v(),
    'driveway_factor': options.drivewayFactor = v(),
    'step_penalty': options.stepPenalty = v(),
    'use_ferry': options.useFerry = v(),
    'use_living_streets': options.useLivingStreets = v(),
    'use_tracks': options.useTracks = v(),
    'use_hills': options.useHills = v(),
    'use_lit': options.useLit = v(),
    'service_penalty': options.servicePenalty = v(),
    'service_factor': options.serviceFactor = v(),
    'max_hiking_difficulty': options.maxHikingDifficulty = v(),
    'bss_rent_cost': options.bssRentCost = v(),
    'bss_rent_penalty': options.bssRentPenalty = v(),
    'shortest': options.shortest = true,
    'transit_start_end_max_distance': options.transitStartEndMaxDistance = v(),
    'transit_transfer_max_distance': options.transitTransferMaxDistance = v(),
  };
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late String config;

  setUpAll(() async {
    await initializeSdk();
    config = await rootBundle.loadString('assets/valhalla.json');
  });

  testWidgets(
    'GLRouteBuilder makes a route with a leg, target points and maneuvers',
    (tester) async {
      final builder = GLRouteBuilder();
      // Nothing added yet.
      expect(builder.build(), isNull);
      expect(
        () => builder.addManeuver(GLManeuverType.start, const []),
        throwsGLMap(GLMapErrorKind.invalidArgument),
      );
      expect(
        () => builder.addManeuver(
          GLManeuverType.start,
          _points(_line),
          heights: [1, 2],
        ),
        throwsGLMap(GLMapErrorKind.invalidArgument),
      );
      builder.dispose();
      builder.dispose();
      expect(builder.isDisposed, isTrue);
      expect(builder.build, throwsDisposed);
      expect(() => builder.setLanguage('en'), throwsDisposed);
      expect(() => builder.addLane({GLRouteTurnLane.left}), throwsDisposed);

      final route = _route();
      final expected = _length(_line);
      expect(route.length, closeTo(expected, expected * 0.01));
      expect(route.duration, closeTo(260, 0.5));
      expect(route.language, 'en');
      expect(route.legsCount, 1);
      expect(route.lengthOfLeg(0), closeTo(route.length, 1));
      expect(route.durationOfLeg(0), closeTo(260, 0.5));
      expect(() => route.lengthOfLeg(1), throwsRangeError);
      expect(() => route.durationOfLeg(-1), throwsRangeError);

      expect(route.targetPointsCount, 2);
      final from = route.targetPoint(0), to = route.targetPoint(1);
      expect(from.point.lat, closeTo(_line.first.lat, 1e-6));
      expect(from.point.lon, closeTo(_line.first.lon, 1e-6));
      expect(from.heading, 30);
      expect(from.type, GLRoutePointType.breakPoint);
      expect(to.point.lat, closeTo(_line.last.lat, 1e-6));
      expect(to.heading.isNaN, isTrue);
      expect(to.type, GLRoutePointType.breakThrough);
      expect(() => route.targetPoint(2), throwsRangeError);

      final maneuvers = route.maneuvers;
      expect(identical(route.maneuvers, maneuvers), isTrue);
      expect(maneuvers.map((m) => m.type), [
        GLManeuverType.start,
        GLManeuverType.right,
        GLManeuverType.destination,
      ]);
      expect(maneuvers.map((m) => m.index), [0, 1, 2]);
      final first = maneuvers[0], second = maneuvers[1], last = maneuvers[2];
      expect(first.shortInstruction, 'Head north');
      expect(first.transitionInstruction, 'Head north on Main Street.');
      expect(
        first.verbalPreTransitionInstruction,
        'Head north for 600 meters.',
      );
      expect(first.verbalTransitionInstruction, 'Head north.');
      expect(first.verbalPostTransitionInstruction, 'Continue for 600 meters.');
      expect(second.shortInstruction, 'Turn right');
      expect(second.transitionInstruction, isNull);
      expect(second.verbalPreTransitionInstruction, isNull);
      expect(second.verbalTransitionInstruction, isNull);
      expect(second.verbalPostTransitionInstruction, isNull);
      expect(last.shortInstruction, 'Arrive');
      expect(first.time, 120);
      expect(second.time, 140);
      expect(
        first.length,
        closeTo(_length(_line.sublist(0, 3)), expected * 0.01),
      );
      expect(first.length + second.length, closeTo(route.length, 1));
      expect(last.length, 0);
      expect(first.startPoint, _near(GLMapPoint.fromGeoPoint(_line[0])));
      expect(first.endPoint, _near(GLMapPoint.fromGeoPoint(_line[2])));
      expect(second.startPoint, first.endPoint);
      expect(second.endPoint, _near(GLMapPoint.fromGeoPoint(_line[4])));
      expect(last.startPoint, second.endPoint);
      expect(maneuvers.map((m) => (m.lineStartIndex, m.lineEndIndex)), [
        (0, 2),
        (2, 4),
        (4, 4),
      ]);
      expect(maneuvers.map((m) => m.roundaboutExitCount), [null, null, null]);

      // The lanes of the turn, from the left.
      expect(maneuvers.map((m) => m.lanesCount), [0, 2, 0]);
      expect(second.turnDirectionsAtLane(0), {
        GLRouteTurnLane.left,
        GLRouteTurnLane.through,
      });
      expect(second.validTurnAtLane(0), isEmpty);
      expect(second.activeTurnAtLane(0), isEmpty);
      expect(second.turnDirectionsAtLane(1), {
        GLRouteTurnLane.through,
        GLRouteTurnLane.right,
      });
      expect(second.validTurnAtLane(1), {GLRouteTurnLane.right});
      expect(second.activeTurnAtLane(1), {GLRouteTurnLane.right});
      expect(() => second.turnDirectionsAtLane(2), throwsRangeError);
      expect(() => first.validTurnAtLane(0), throwsRangeError);

      // The line of the leg is shared by its maneuvers; each call gives an object to dispose.
      final points = route.points();
      expect(points, hasLength(10));
      expect(
        GLMapPoint(points[0], points[1]),
        _near(GLMapPoint.fromGeoPoint(_line[0])),
      );
      expect(GLMapPoint(points[8], points[9]), second.endPoint);
      for (var n = 0; n < 2; n++) {
        final line = second.line();
        expect(line.type, GLMapVectorObjectType.line);
        expect(line.points(), points);
        line.dispose();
      }
      final box = route.bbox;
      expect(
        box,
        GLMapBBox.fromPoints([
          for (var n = 0; n < points.length; n += 2)
            GLMapPoint(points[n], points[n + 1]),
        ]),
      );

      expect(identical(route.nextManeuver(first), second), isTrue);
      expect(identical(route.nextManeuver(second), last), isTrue);
      expect(route.nextManeuver(last), isNull);
      expect(route.previousManeuver(first), isNull);
      expect(identical(route.previousManeuver(last), second), isTrue);
      final other = _route();
      expect(route.nextManeuver(other.maneuvers.first), isNull);
      expect(route.previousManeuver(other.maneuvers.last), isNull);
      other.dispose();

      expect(
        route.approachAlert('Turn right.', 200),
        allOf(contains('200'), contains('urn right')),
      );
      expect(route.alternates, isEmpty);
      expect(route.heightData, isNull);

      route.dispose();
      route.dispose();
      expect(route.isDisposed, isTrue);
      expect(() => route.length, throwsDisposed);
      expect(() => route.maneuvers, throwsDisposed);
      expect(() => route.points(), throwsDisposed);
      expect(() => route.toJSON(), throwsDisposed);
      expect(() => route.trackData(Colors.red), throwsDisposed);
      // The maneuvers went with their route.
      expect(() => first.type, throwsDisposed);
      expect(() => second.shortInstruction, throwsDisposed);
      expect(() => last.line(), throwsDisposed);
    },
  );

  testWidgets('a builder is ready for another route after it has built one', (
    tester,
  ) async {
    final builder = GLRouteBuilder()
      ..addManeuver(GLManeuverType.start, _points(_line.sublist(0, 2)))
      ..addManeuver(GLManeuverType.destination, _points([_line[1]]));
    final short = builder.build()!;
    // The route that has been built does not grow with the builder.
    expect(builder.build(), isNull);
    builder
      ..addManeuver(GLManeuverType.start, _points(_line))
      ..addManeuver(GLManeuverType.destination, _points([_line.last]));
    final long = builder.build()!;
    builder.dispose();
    expect(short.points(), hasLength(4));
    expect(short.maneuvers, hasLength(2));
    expect(long.points(), hasLength(10));
    expect(long.length, greaterThan(short.length * 2));
    expect(short.language, isNull);
    expect(short.targetPointsCount, 0);
    short.dispose();
    long.dispose();

    // A line object: straight maneuvers and an arrival.
    final line = GLMapVectorObject.createGeoLine(_line);
    final point = GLMapVectorObject.createGeoPoint(_line.first);
    final lines = GLRouteBuilder();
    expect(
      () => lines.addLine(point),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    lines.addLine(line);
    final route = lines.build()!;
    lines.dispose();
    line.dispose();
    point.dispose();
    expect(route.maneuvers.map((m) => m.type), [
      GLManeuverType.stayStraight,
      GLManeuverType.destination,
    ]);
    expect(route.points(), hasLength(10));
    expect(route.length, closeTo(_length(_line), _length(_line) * 0.01));
    route.dispose();
  });

  testWidgets('heights of a route: stored ones, requests, cancellation', (
    tester,
  ) async {
    final builder = GLRouteBuilder()
      ..addManeuver(
        GLManeuverType.start,
        _points(_line.sublist(0, 3)),
        heights: [100, 110, 120],
      )
      ..addManeuver(
        GLManeuverType.right,
        _points(_line.sublist(2)),
        heights: [120, 90, 95.5],
      )
      ..addManeuver(GLManeuverType.destination, _points([_line.last]));
    final high = builder.build()!;
    builder.dispose();
    final heights = high.heightData!;
    expect(heights.min, 90);
    expect(heights.max, 120);
    expect(
      [for (var n = 0; n < 5; n++) heights.heightAtIndex(n)],
      [100, 110, 120, 90, 95.5],
    );
    expect(heights.heightAtIndex(5).isNaN, isTrue);
    expect(heights.heightAtIndex(-1).isNaN, isTrue);
    heights.dispose();
    heights.dispose();
    expect(() => heights.min, throwsDisposed);
    expect(() => heights.heightAtIndex(0), throwsDisposed);
    // A route that has heights answers a request with them.
    final known = await GLRouteElevation.requestOfflineHeightForRoute(high)
        .timeout(_wait);
    expect(known.max, 120);
    known.dispose();
    high.dispose();
    expect(
      () => GLRouteElevation.requestOfflineHeightForRoute(high),
      throwsDisposed,
    );
    expect(() => GLRouteElevation.cancelRequest(high), throwsDisposed);

    // The bundled map has no elevation data.
    final flat = _route();
    expect(flat.heightData, isNull);
    final missing = await _failure(
      GLRouteElevation.requestOfflineHeightForRoute(flat),
    );
    expect(missing.kind, GLMapErrorKind.system);
    // ENOENT.
    expect(missing.code, 2);
    expect(flat.heightData, isNull);

    final cancelled = _failure(
      GLRouteElevation.requestOfflineHeightForRoute(flat),
    );
    GLRouteElevation.cancelRequest(flat);
    expect((await cancelled).kind, GLMapErrorKind.cancelled);
    // Nothing runs: there is nothing to cancel.
    GLRouteElevation.cancelRequest(flat);

    final disposed = _failure(
      GLRouteElevation.requestOfflineHeightForRoute(flat, allowPartial: true),
    );
    flat.dispose();
    expect((await disposed).kind, GLMapErrorKind.disposed);
    // Late answers of the cancelled requests must not break anything.
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });

  testWidgets('a route travels as JSON with its alternates', (tester) async {
    final route = _route();
    final json = route.toJSON();
    final trip = (jsonDecode(json) as Map<String, dynamic>)['trip'];
    expect(trip, isA<Map<String, dynamic>>());

    final copy = GLRoute.fromJSON(json);
    expect(copy.length, closeTo(route.length, 1));
    expect(copy.duration, closeTo(route.duration, 0.5));
    expect(copy.language, 'en');
    expect(copy.targetPointsCount, 2);
    expect(copy.targetPoint(1).type, GLRoutePointType.breakThrough);
    expect(
      copy.maneuvers.map((m) => m.type),
      route.maneuvers.map((m) => m.type),
    );
    expect(
      copy.maneuvers.map((m) => m.shortInstruction),
      route.maneuvers.map((m) => m.shortInstruction),
    );
    expect(
      copy.maneuvers[0].verbalPostTransitionInstruction,
      'Continue for 600 meters.',
    );
    expect(copy.points(), _nearAll(route.points()));
    expect(copy.alternates, isEmpty);
    copy.dispose();

    final withAlternates = GLRoute.fromJSON(
      jsonEncode({
        'trip': trip,
        'alternates': [
          {'trip': trip},
          {'trip': trip},
        ],
      }),
    );
    final alternates = withAlternates.alternates;
    expect(alternates, hasLength(2));
    expect(identical(withAlternates.alternates, alternates), isTrue);
    for (final alternate in alternates) {
      expect(alternate.length, closeTo(route.length, 1));
      expect(alternate.maneuvers, hasLength(3));
      expect(alternate.alternates, isEmpty);
      expect(alternate.points(), _nearAll(route.points()));
    }
    int alternatesIn(String text) =>
        ((jsonDecode(text) as Map<String, dynamic>)['alternates'] as List?)
            ?.length ??
        0;
    expect(alternatesIn(withAlternates.toJSON()), 2);
    expect(alternatesIn(alternates[0].toJSON()), 0);

    // An alternate belongs to its route: disposing it only gives up its use.
    final kept = alternates[1].maneuvers.first;
    alternates[0].dispose();
    alternates[0].dispose();
    expect(alternates[0].isDisposed, isTrue);
    expect(() => alternates[0].length, throwsDisposed);
    expect(alternatesIn(withAlternates.toJSON()), 2);
    expect(alternates[1].length, closeTo(route.length, 1));
    withAlternates.dispose();
    expect(alternates[1].isDisposed, isTrue);
    expect(() => alternates[1].maneuvers, throwsDisposed);
    expect(() => kept.type, throwsDisposed);

    for (final text in ['', 'not a route', '{}', '{"trip":{}}', '[1,2]']) {
      expect(
        () => GLRoute.fromJSON(text),
        throwsGLMap(GLMapErrorKind.invalidArgument),
        reason: text,
      );
    }
    route.dispose();
  });

  testWidgets('the track data of a route draws on a map', (tester) async {
    final map = await pumpMap(tester, center: _line[2], zoom: 13);
    final route = _route();
    final style = GLMapVectorStyle.createStyle('{width:8pt;}');
    final track = GLMapTrack(4)..progressColor = Colors.grey;
    map.add(track);

    final green = route.trackData(const Color(0xFF14B464));
    expect(green.bbox, route.bbox);
    expect(green.length, greaterThan(0));
    track.setData(green, style);
    map.animate((animation) {
      animation.duration = 0.2;
      map
        ..mapCenter = green.bbox.center
        ..mapZoom = 14;
    });
    await frames(tester, 600);
    expect(map.mapCenter.x, closeTo(green.bbox.center.x, 2));

    // The same colour again after the first object has been disposed, then another colour.
    green.dispose();
    green.dispose();
    expect(() => green.bbox, throwsDisposed);
    final again = route.trackData(const Color(0xFF14B464));
    expect(again.bbox, route.bbox);
    final red = route.trackData(Colors.red);
    expect(red.bbox, route.bbox);
    expect(again.bbox, route.bbox);
    track
      ..setData(red, style)
      ..progressIndex = 2.5;
    await frames(tester);
    again.dispose();
    // The track data outlives its route.
    route.dispose();
    expect(red.bbox.isEmpty, isFalse);
    track.setData(red, style);
    await frames(tester);

    map.remove(track);
    for (final GLNativeObject object in [track, red, style]) {
      object.dispose();
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('GLRouteTracker follows a traveller: on route, off route, progress', (
    tester,
  ) async {
    final route = _route();
    final maneuvers = route.maneuvers;
    final total = route.length;
    final tracker = GLRouteTracker(route);
    expect(tracker.currentRoute, 0);
    expect(tracker.nextShortInstruction, isNull);

    // At the start, heading along the first segment.
    final ahead = tracker.updateLocation(
      _line[0],
      userBearing: _line[0].bearingAngle(_line[1]),
    );
    String state() =>
        'onRoute=${tracker.onRoute} progress=${tracker.progressIndex} from=${tracker.distanceFromRoute} '
        'left=${tracker.remainingDistance}/${tracker.remainingDuration} next=${tracker.distanceToNextManeuver} '
        'last=${tracker.distanceToLastPoint} bearing=${tracker.bearingAngleOnRoute} text=${tracker.nextShortInstruction}';
    debugPrint('ROUTE_TRACKER_AT_START ahead=${ahead?.index} ${state()}');
    expect(identical(ahead, maneuvers[1]), isTrue);
    expect(tracker.onRoute, isTrue);
    expect(tracker.progressIndex, closeTo(0, 0.01));
    expect(tracker.distanceFromRoute, lessThan(2));
    expect(tracker.remainingDistance, closeTo(total, 2));
    expect(tracker.remainingDuration, closeTo(260, 1));
    expect(tracker.distanceToNextManeuver, closeTo(maneuvers[0].length, 2));
    expect(
      tracker.distanceToLastPoint,
      closeTo(_line.first.distance(_line.last), 2),
    );
    expect(tracker.locationOnRoute, _near(GLMapPoint.fromGeoPoint(_line[0])));
    expect(
      tracker.bearingAngleOnRoute,
      closeTo(_line[0].bearingAngle(_line[1]), 0.5),
    );
    expect(tracker.nextShortInstruction, 'Turn right');
    expect(tracker.didPassPoint(_line[1], 30), isFalse);
    final segment = tracker.bboxForSegment(300);
    expect(segment.isEmpty, isFalse);
    expect(segment.contains(tracker.locationOnRoute), isTrue);
    expect(route.bbox.intersects(segment), isTrue);
    expect(segment.size.x, lessThan(route.bbox.size.x));
    debugPrint(
      'ROUTE_TRACKER_START target=${tracker.currentTargetPointIndex} passRoute=${tracker.didPassRoute(0)}',
    );

    // Half way along the first segment.
    final half = GLMapGeoPoint(
      (_line[0].lat + _line[1].lat) / 2,
      (_line[0].lon + _line[1].lon) / 2,
    );
    final atHalf = tracker.updateLocation(half);
    debugPrint('ROUTE_TRACKER_AT_HALF ahead=${atHalf?.index} ${state()}');
    expect(identical(atHalf, maneuvers[1]), isTrue);
    expect(tracker.onRoute, isTrue);
    expect(tracker.progressIndex, closeTo(0.5, 0.02));
    expect(tracker.remainingDistance, lessThan(total - 100));
    expect(tracker.remainingDuration, lessThan(260));

    // Far from the route.
    final away = GLMapGeoPoint(half.lat + 0.01, half.lon - 0.01);
    final offRoute = tracker.updateLocation(away);
    debugPrint('ROUTE_TRACKER_AWAY ahead=${offRoute?.index} ${state()}');
    expect(tracker.onRoute, isFalse);
    expect(tracker.distanceFromRoute, greaterThan(500));

    // Back on it after the turn: the arrival is ahead.
    final later = tracker.updateLocation(_line[3]);
    debugPrint('ROUTE_TRACKER_AT_3 ahead=${later?.index} ${state()}');
    expect(identical(later, maneuvers[2]), isTrue);
    expect(tracker.onRoute, isTrue);
    expect(tracker.progressIndex, closeTo(3, 0.02));
    expect(tracker.nextShortInstruction, 'Arrive');
    expect(tracker.didPassPoint(_line[1], 30), isTrue);
    expect(tracker.didPassPoint(away, 30), isFalse);
    expect(
      tracker.distanceToNextManeuver,
      closeTo(_line[3].distance(_line[4]), 2),
    );

    final atEnd = tracker.updateLocation(_line[4]);
    debugPrint('ROUTE_TRACKER_AT_END ahead=${atEnd?.index} ${state()}');
    expect(tracker.onRoute, isTrue);
    expect(tracker.progressIndex, closeTo(4, 0.02));
    expect(tracker.remainingDistance, lessThan(2));
    expect(tracker.distanceToLastPoint, lessThan(2));

    tracker.currentTargetPointIndex = 1;
    expect(tracker.currentTargetPointIndex, 1);
    expect(() => tracker.currentTargetPointIndex = -1, throwsRangeError);
    expect(() => tracker.currentRoute = 1, throwsRangeError);
    expect(() => tracker.didPassRoute(1), throwsRangeError);
    tracker.currentRoute = 0;
    expect(tracker.currentRoute, 0);

    tracker.dispose();
    tracker.dispose();
    expect(tracker.isDisposed, isTrue);
    expect(() => tracker.onRoute, throwsDisposed);
    expect(() => tracker.updateLocation(_line[0]), throwsDisposed);
    expect(() => tracker.bboxForSegment(10), throwsDisposed);

    expect(
      () => GLRouteTracker.withRoutes(const []),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    expect(
      () => GLRouteTracker.withRoutes([route], currentRoute: 1),
      throwsRangeError,
    );
    route.dispose();
    expect(() => GLRouteTracker(route), throwsDisposed);
  });

  testWidgets('a tracker of several routes follows the one the traveller takes', (
    tester,
  ) async {
    final main = _route(), side = _route(tail: _branch);
    final tracker = GLRouteTracker.withRoutes([main, side]);
    expect(tracker.currentRoute, 0);
    tracker.updateLocation(_line[0]);
    tracker.updateLocation(_line[1]);
    expect(tracker.onRoute, isTrue);
    expect(tracker.currentRoute, 0);
    // Past the fork, on the branch.
    final onBranch = tracker.updateLocation(
      _branch[1],
      userBearing: _branch[0].bearingAngle(_branch[1]),
    );
    debugPrint(
      'ROUTE_TRACKER_BRANCH current=${tracker.currentRoute} onRoute=${tracker.onRoute} passed=${tracker.didPassRoute(0)}/${tracker.didPassRoute(1)}',
    );
    expect(tracker.currentRoute, 1);
    expect(tracker.onRoute, isTrue);
    expect(identical(onBranch, side.maneuvers[2]), isTrue);

    // The application may choose the route as well.
    tracker.currentRoute = 0;
    expect(tracker.currentRoute, 0);
    final chosen = tracker.updateLocation(_line[3]);
    expect(tracker.onRoute, isTrue);
    expect(identical(chosen, main.maneuvers[2]), isTrue);

    final second = GLRouteTracker.withRoutes([main, side], currentRoute: 1);
    expect(second.currentRoute, 1);
    final first = second.updateLocation(_line[0]);
    expect(identical(first, side.maneuvers[1]), isTrue);
    expect(second.remainingDistance, closeTo(side.length, 2));
    second.dispose();
    tracker.dispose();
    main.dispose();
    side.dispose();
  });

  testWidgets(
    'GLRouteRequest takes points, every mode and every costing option',
    (tester) async {
      final request = GLRouteRequest();
      Map<String, dynamic> json() =>
          jsonDecode(request.json) as Map<String, dynamic>;
      expect(request.mode, GLRouteMode.auto);
      expect(request.optimize, isFalse);
      expect(request.unitSystem, GLUnitSystem.international);
      expect(request.locale, isNotEmpty);
      expect(request.json, isEmpty);
      expect(request.alternates, 2);

      request
        ..addPoint(GLRoutePoint(_line[0], heading: 90))
        ..addPoint(GLRoutePoint(_line[2], type: GLRoutePointType.via))
        ..addPoint(
          const GLRoutePoint(
            GLMapGeoPoint(42.4335, 19.2545),
            type: GLRoutePointType.through,
          ),
        )
        ..addPoint(GLRoutePoint(_line[4], type: GLRoutePointType.breakThrough));
      var sent = json();
      final locations = sent['locations'] as List;
      expect(locations, hasLength(4));
      expect(locations[0]['lat'], closeTo(_line[0].lat, 1e-6));
      expect(locations[0]['lon'], closeTo(_line[0].lon, 1e-6));
      expect(locations[0]['heading'], 90);
      expect(locations.map((point) => (point as Map)['type']), [
        null,
        'via',
        'through',
        'break_through',
      ]);
      expect(sent['costing'], 'auto');
      expect(sent['units'], 'km');
      expect(sent['language'], request.locale);
      expect(sent['alternates'], 2);

      request
        ..optimize = true
        ..alternates = 0
        ..locale = 'de'
        ..unitSystem = GLUnitSystem.imperial
        ..setRequestID('trip-7')
        ..addExcludeLocation(GLRoutePoint(_line[1]))
        ..addExcludePolygon(_branch);
      expect(request.optimize, isTrue);
      expect(request.alternates, 0);
      expect(request.locale, 'de');
      expect(request.unitSystem, GLUnitSystem.imperial);
      sent = json();
      expect(sent['language'], 'de');
      expect(sent['units'], 'mi');
      expect(sent['id'], 'trip-7');
      expect(sent.containsKey('alternates'), isFalse);
      expect(sent['exclude_locations'], hasLength(1));
      expect(sent['exclude_polygons'], [
        [
          for (final point in _branch) [point.lon, point.lat],
        ],
      ]);
      request
        ..alternates = 3
        ..locale = ''
        ..unitSystem = GLUnitSystem.international;
      expect(request.locale, isEmpty);
      expect(json().containsKey('language'), isFalse);
      expect(json()['alternates'], 3);
      request.locale = 'en';

      // Every mode with the default options of the routing engine.
      const names = [
        'auto',
        'bicycle',
        'pedestrian',
        'straight',
        'bus',
        'bikeshare',
        'truck',
        'taxi',
        'motor_scooter',
        'motorcycle',
      ];
      for (final mode in GLRouteMode.values) {
        request.setModeWithDefaultOptions(mode);
        expect(request.mode, mode);
        expect(json()['costing'], names[mode.index]);
      }

      // Every member of every options class reaches the request under its own name.
      var number = 0;
      double v() => ++number / 64;
      void check(GLRouteMode mode, Map<String, Object> options) {
        expect(request.mode, mode);
        sent = json();
        expect(sent['costing'], names[mode.index]);
        expect(
          (sent['costing_options'] as Map)[names[mode.index]],
          options,
          reason: mode.name,
        );
      }

      final auto = CostingOptionsAuto();
      final autoJson = _auto(auto, v);
      request.setAutoWithOptions(auto);
      check(GLRouteMode.auto, autoJson);
      request.setBusWithOptions(auto);
      check(GLRouteMode.bus, autoJson);
      request.setTaxiWithOptions(auto);
      check(GLRouteMode.taxi, autoJson);
      final truck = CostingOptionsTruck();
      final truckJson = _truck(truck, v);
      request.setTruckWithOptions(truck);
      check(GLRouteMode.truck, truckJson);
      number = 0;
      final bicycle = CostingOptionsBicycle();
      final bicycleJson = _bicycle(bicycle, v);
      request.setBicycleWithOptions(bicycle);
      check(GLRouteMode.bicycle, bicycleJson);
      request.setBikeshareWithOptions(bicycle);
      check(GLRouteMode.bikeshare, bicycleJson);
      final scooter = CostingOptionsMotorScooter();
      final scooterJson = _motorScooter(scooter, v);
      request.setMotorScooterWithOptions(scooter);
      check(GLRouteMode.motorScooter, scooterJson);
      final motorcycle = CostingOptionsMotorcycle();
      final motorcycleJson = _motorcycle(motorcycle, v);
      request.setMotorcycleWithOptions(motorcycle);
      check(GLRouteMode.motorcycle, motorcycleJson);
      number = 0;
      final pedestrian = CostingOptionsPedestrian();
      final pedestrianJson = _pedestrian(pedestrian, v);
      request.setPedestrianWithOptions(pedestrian);
      check(GLRouteMode.pedestrian, pedestrianJson);
      // Options left at their defaults add nothing to the request.
      request.setPedestrianWithOptions(CostingOptionsPedestrian());
      expect(json().containsKey('costing_options'), isFalse);
      request.setStraightWithOptions(CostingOptionsStraight());
      expect(request.mode, GLRouteMode.straight);

      request.dispose();
      request.dispose();
      expect(request.isDisposed, isTrue);
      expect(() => request.json, throwsDisposed);
      expect(() => request.mode, throwsDisposed);
      expect(() => request.addPoint(GLRoutePoint(_line[0])), throwsDisposed);
      expect(() => request.setAutoWithOptions(auto), throwsDisposed);
      expect(() => request.startOffline(config), throwsDisposed);
      expect(request.startOnline, throwsDisposed);
      expect(request.cancel, throwsDisposed);
    },
  );

  testWidgets(
    'a request is answered: straight routes, missing navigation data, cancellation',
    (tester) async {
      GLRouteRequest request(GLRouteMode mode) => GLRouteRequest()
        ..addPoint(GLRoutePoint(_line[0]))
        ..addPoint(GLRoutePoint(_line[2]))
        ..addPoint(GLRoutePoint(_line[4]))
        ..locale = 'en'
        ..setModeWithDefaultOptions(mode);

      // The straight mode needs neither the service nor navigation data.
      final straight = request(GLRouteMode.straight);
      final expected = _length([_line[0], _line[2], _line[4]]);
      for (final offline in [true, false]) {
        final route =
            await (offline
                    ? straight.startOffline(config)
                    : straight.startOnline())
                .timeout(_wait);
        expect(route.length, closeTo(expected, expected * 0.01));
        expect(route.targetPointsCount, 3);
        expect(route.targetPoint(2).point.lat, closeTo(_line[4].lat, 1e-6));
        final points = route.points();
        expect(points.length, greaterThanOrEqualTo(6));
        expect(
          GLMapPoint(points[0], points[1]),
          _near(GLMapPoint.fromGeoPoint(_line[0])),
        );
        expect(
          GLMapPoint(points[points.length - 2], points.last),
          _near(GLMapPoint.fromGeoPoint(_line[4])),
        );
        // A leg for each pair of points, without times and texts.
        expect(route.legsCount, 2);
        expect(route.duration, 0);
        expect(route.maneuvers.map((m) => m.type), [
          GLManeuverType.start,
          GLManeuverType.destination,
          GLManeuverType.start,
          GLManeuverType.destination,
        ]);
        final tracker = GLRouteTracker(route);
        tracker.updateLocation(_line[2]);
        expect(tracker.onRoute, isTrue);
        expect(
          tracker.remainingDistance,
          closeTo(expected / 2, expected * 0.2),
        );
        tracker.dispose();
        route.dispose();
      }
      straight.dispose();

      // The bundled map has no navigation data: every other mode fails the same way.
      for (final mode in GLRouteMode.values) {
        if (mode == GLRouteMode.straight) continue;
        final failing = request(mode);
        final error = await _failure(failing.startOffline(config));
        expect(
          error.kind,
          GLMapErrorKind.valhalla,
          reason: '${mode.name} $error',
        );
        expect(error.message, contains('No navigation data'));
        failing.dispose();
      }

      // A request without points is refused.
      final empty = GLRouteRequest();
      final refused = await _failure(empty.startOffline(config));
      expect(refused.kind, GLMapErrorKind.system);
      // EINVAL.
      expect(refused.code, 22);
      empty.dispose();

      final pending = request(GLRouteMode.auto);
      final first = _failure(pending.startOffline(config));
      final second = _failure(pending.startOffline(config));
      pending.cancel();
      expect((await first).kind, GLMapErrorKind.cancelled);
      expect((await second).isCancelled, isTrue);
      // The request works again after a cancellation.
      expect(
        (await _failure(pending.startOffline(config))).kind,
        GLMapErrorKind.valhalla,
      );
      pending.cancel();
      final last = _failure(pending.startOffline(config));
      pending.dispose();
      expect((await last).kind, GLMapErrorKind.disposed);
      // Late answers of the cancelled requests must not break anything.
      await Future<void>.delayed(const Duration(milliseconds: 500));
    },
  );

  test('route points are values', () {
    const point = GLRoutePoint(GLMapGeoPoint(1, 2));
    expect(point.heading.isNaN, isTrue);
    expect(point.type, GLRoutePointType.breakPoint);
    expect(point.originalIndex, -1);
    expect(point, const GLRoutePoint(GLMapGeoPoint(1, 2)));
    expect(point.hashCode, const GLRoutePoint(GLMapGeoPoint(1, 2)).hashCode);
    expect(point, isNot(const GLRoutePoint(GLMapGeoPoint(1, 2), heading: 5)));
    expect(
      point,
      isNot(
        const GLRoutePoint(GLMapGeoPoint(1, 2), type: GLRoutePointType.via),
      ),
    );
  });
}
