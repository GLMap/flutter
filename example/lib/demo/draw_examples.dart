import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:glmap/glmap.dart';
import 'package:geolocator/geolocator.dart';

import 'common.dart';

class ImageDemo extends StatefulWidget {
  const ImageDemo({super.key});
  @override
  State<ImageDemo> createState() => _ImageDemoState();
}

class _ImageDemoState extends MapDemoState<ImageDemo> {
  GLMapImage? image;

  @override
  String get title => 'Image';
  @override
  String get api => 'GLMapImage · tap to move the pin';
  @override
  Future<void> ready(GLMapController controller) async {
    final pin = image = own(centeredImage(own(await pinImage())))
      ..position = GLMapPoint.fromGeoPoint(center);
    controller.add(pin);
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async => map!.animate((animation) {
    animation.duration = 0.3;
    image?.position = GLMapPoint.fromGeoPoint(tap.geoPoint);
  });

  @override
  Widget controls() => button(
    'Reset pin',
    () async => image?.position = GLMapPoint.fromGeoPoint(center),
  );
}

class ImageGroupDemo extends StatefulWidget {
  const ImageGroupDemo({super.key});
  @override
  State<ImageGroupDemo> createState() => _ImageGroupDemoState();
}

class _ImageGroupDemoState extends MapDemoState<ImageGroupDemo> {
  GLMapMarkerLayer? layer;
  GLMapVectorObjectList? objects;

  final points = [...sampleLine];
  @override
  String get title => 'Image Group';
  @override
  String get api => 'GLMapMarkerLayer · long press to add, tap to remove';
  void draw() {
    final next = GLMapVectorObject.createFromGeoJSON(pointGeoJson(points));
    layer!.replace(next);
    objects?.dispose();
    objects = next;
    message('${points.length} pins share one image');
  }

  @override
  Future<void> ready(GLMapController controller) async {
    final styles = own(GLMapMarkerStyleCollection())
      ..addStyle('pin', own(await pinImage(Colors.deepOrange)));
    final first = objects = GLMapVectorObject.createFromGeoJSON(
      pointGeoJson(points),
    );
    layer = own(
      GLMapMarkerLayer(
        first,
        own(GLMapVectorCascadeStyle.createStyle(markerStyle)),
        styles,
        drawOrder: 3,
      ),
    );
    controller.add(layer!);
    message('${points.length} pins share one image');
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    var nearest = -1;
    var distance = 32.0;
    for (var i = 0; i < points.length; i++) {
      final d =
          (map!.makeDisplayPointFromGeoPoint(points[i]) - tap.point).distance;
      if (d < distance) {
        nearest = i;
        distance = d;
      }
    }
    if (nearest >= 0) points.removeAt(nearest);
    draw();
  }

  @override
  Future<void> longPressed(GLMapGestureEvent press) async {
    points.add(press.geoPoint);
    draw();
  }

  @override
  Widget controls() => button('Reset group', () async {
    points
      ..clear()
      ..addAll(sampleLine);
    draw();
  });

  @override
  void dispose() {
    super.dispose();
    objects?.dispose();
  }
}

class MarkerClusteringDemo extends StatefulWidget {
  const MarkerClusteringDemo({super.key});
  @override
  State<MarkerClusteringDemo> createState() => _MarkerClusteringDemoState();
}

class _MarkerClusteringDemoState extends MapDemoState<MarkerClusteringDemo> {
  GLMapMarkerLayer? layer;
  late final styles = own(GLMapMarkerStyleCollection());
  late final cascade = own(GLMapVectorCascadeStyle.createStyle(markerStyle));
  late final objects = own(
    GLMapVectorObject.createFromGeoJSON(
      pointGeoJson(
        List.generate(
          400,
          (i) => GLMapGeoPoint(
            42.425 + (i ~/ 20) * 0.001,
            19.245 + (i % 20) * 0.0015,
          ),
        ),
      ),
    ),
  );
  bool clustered = true;
  @override
  String get title => 'Markers & Clustering';
  @override
  String get api => 'GLMapMarkerLayer · MapCSS · native clustering';
  Future<void> draw() async {
    layer?.dispose();
    layer = GLMapMarkerLayer(
      objects,
      cascade,
      styles,
      clusteringRadius: clustered ? 32 : 0,
      drawOrder: 3,
    );
    map!.add(layer!);
  }

  @override
  Future<void> ready(GLMapController controller) async {
    styles.addStyle('pin', own(await pinImage(Colors.amber)));
    await draw();
    message('400 markers · zoom in to separate clusters');
  }

  @override
  Widget controls() => SwitchListTile(
    title: const Text('Native clustering'),
    value: clustered,
    onChanged: (v) {
      setState(() => clustered = v);
      run(draw);
    },
  );

  @override
  void dispose() {
    layer?.dispose();
    super.dispose();
  }
}

class BalloonDemo extends StatefulWidget {
  const BalloonDemo({super.key});
  @override
  State<BalloonDemo> createState() => _BalloonDemoState();
}

class _BalloonDemoState extends MapDemoState<BalloonDemo> {
  GLMapBalloon? balloon;
  late final textStyle = own(
    GLMapVectorStyle.createStyle('{text-color:#172B4D;font-size:15;}'),
  );

  @override
  String get title => 'Balloon';
  @override
  String get api => 'GLMapBalloon · native text and background';
  @override
  Future<void> ready(GLMapController controller) async {
    final pin = own(await pinImage());
    for (final point in sampleLine) {
      final image = own(centeredImage(pin))
        ..position = GLMapPoint.fromGeoPoint(point);
      controller.add(image);
    }
    balloon = own(GLMapBalloon(8))
      ..setBackgroundImage(own(await balloonImage()), const EdgeInsets.all(20));
    message('Tap a pin to show its balloon');
  }

  void show(int index) {
    final current = balloon!
      ..setText(
        'Landmark ${index + 1}',
        textStyle,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      )
      ..position = GLMapPoint.fromGeoPoint(sampleLine[index]);
    map!.add(current);
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    for (var i = 0; i < sampleLine.length; i++) {
      final point = map!.makeDisplayPointFromGeoPoint(sampleLine[i]);
      if ((point - tap.point).distance < 32) return show(i);
    }
  }

  @override
  Widget controls() => button('Show first landmark', () async => show(0));
}

class LinesPolygonsDemo extends StatefulWidget {
  const LinesPolygonsDemo({super.key});
  @override
  State<LinesPolygonsDemo> createState() => _LinesPolygonsDemoState();
}

class _LinesPolygonsDemoState extends MapDemoState<LinesPolygonsDemo> {
  late final layer = own(GLMapVectorLayer(1));
  late final objects = own(GLMapVectorObjectList())
    ..add(own(GLMapVectorObject.createGeoLine(sampleLine)))
    ..add(
      own(
        GLMapVectorObject.createGeoPolygon(const [
          [
            GLMapGeoPoint(42.427, 19.261),
            GLMapGeoPoint(42.427, 19.274),
            GLMapGeoPoint(42.434, 19.274),
            GLMapGeoPoint(42.434, 19.261),
            GLMapGeoPoint(42.427, 19.261),
          ],
        ]),
      ),
    );
  bool alternate = false;
  @override
  String get title => 'Lines & Polygons';
  @override
  String get api => 'GLMapVectorLayer · geometry and MapCSS';
  Future<void> draw() async {
    final style = GLMapVectorCascadeStyle.createStyle(
      alternate
          ? 'line{width:8pt;color:#E34B52;} area{fill-color:#2764E180;color:#2764E1;}'
          : 'line{width:5pt;color:#2764E1;} area{fill-color:#F29A3860;color:#F29A38;}',
    );
    await layer.setVectorObjects(objects, style);
    style.dispose();
  }

  @override
  Future<void> ready(GLMapController controller) async {
    controller.add(layer);
    await draw();
  }

  @override
  Widget controls() => button('Change style', () async {
    alternate = !alternate;
    await draw();
  });
}

class GeoJsonDemo extends StatefulWidget {
  const GeoJsonDemo({super.key});
  @override
  State<GeoJsonDemo> createState() => _GeoJsonDemoState();
}

class _GeoJsonDemoState extends MapDemoState<GeoJsonDemo> {
  GLMapVectorLayer? layer;
  GLMapVectorObjectList? objects;
  late final style = own(
    GLMapVectorCascadeStyle.createStyle(
      'area{fill-color:#3498DB40;width:1.5pt;color:#2C3E50;}',
    ),
  );
  @override
  String get title => 'GeoJSON';
  @override
  String get api => 'GeoJSON asset · vector layer · native hit testing';
  @override
  GLMapGeoPoint get center => const GLMapGeoPoint(54, -3);
  @override
  double get zoom => 5;
  Future<void> draw() async {
    objects ??= GLMapVectorObject.createFromGeoJSON(
      await rootBundle.loadString('assets/uk_postcodes.geojson'),
    );
    final target = layer ??= GLMapVectorLayer(1);
    map!.add(target);
    await target.setVectorObjects(objects!, style);
    message('Tap a UK postcode region');
  }

  @override
  Future<void> ready(GLMapController controller) => draw();
  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    final list = objects;
    final state = map!.state;
    if (list == null || layer == null || state == null) return;
    final point = GLMapPoint.fromGeoPoint(tap.geoPoint);
    try {
      for (var i = 0; i < list.length; i++) {
        final object = list[i];
        final hit = state.findNearestPointNearObject(point, object, 12);
        final name = hit == null ? null : object.valueForKey('name');
        object.dispose();
        if (hit != null) return message('Selected: ${name ?? 'region $i'}');
      }
      message('No feature here');
    } finally {
      state.dispose();
    }
  }

  @override
  Widget controls() => Wrap(
    spacing: 8,
    children: [
      button('Load GeoJSON', draw),
      button('Remove layer', () async {
        layer?.dispose();
        layer = null;
        message('Layer removed');
      }),
    ],
  );

  @override
  void dispose() {
    layer?.dispose();
    objects?.dispose();
    super.dispose();
  }
}

class TrackArrowsDemo extends StatefulWidget {
  const TrackArrowsDemo({super.key});
  @override
  State<TrackArrowsDemo> createState() => _TrackArrowsDemoState();
}

class _TrackArrowsDemoState extends MapDemoState<TrackArrowsDemo> {
  late final track = own(GLMapTrack(4));
  late final arrow = own(GLMapLineArrow(5));
  late final line = own(GLMapVectorObject.createGeoLine(sampleLine));

  double progress = 0;
  @override
  String get title => 'Track Arrows';
  @override
  String get api => 'GLMapTrack · GLMapLineArrow · track progress';
  @override
  Future<void> ready(GLMapController controller) async {
    // The arrow pattern of the track line is an SVG among the app assets.
    final parser = GLMapStyleParser(const [
      GLMapResourceLocation.defaultStyle,
      GLMapResourceLocation.asset('assets'),
    ]);
    final mapStyle = parser.parseFromResources();
    parser.dispose();
    if (mapStyle != null) {
      controller
        ..setStyle(mapStyle)
        ..reloadTiles();
      mapStyle.dispose();
    }
    final style = own(
      GLMapVectorStyle.createStyle(
        '{width:14pt;fill-image:"track-arrow.svg";}',
      ),
    );
    final data = own(
      GLMapTrackData.fromGeoPoints(
        Float64List.fromList([
          for (final point in sampleLine) ...[point.lat, point.lon],
        ]),
        color: const Color(0xFF2764E1),
      ),
    );
    track
      ..setData(data, style)
      ..progressColor = Colors.grey;
    final head = GLMapVectorImageFactory.imageFromSvg(
      'assets/track-arrow.svg',
      scale: 2,
      tint: const Color(0xFF1EB464),
    );
    if (head != null) {
      arrow
        ..setLineStyle(style, own(head))
        ..setLine(line, sampleLine.length ~/ 2);
      controller.add(arrow);
    }
    controller.add(track);
  }

  @override
  Widget controls() => Slider(
    value: progress,
    max: (sampleLine.length - 1).toDouble(),
    label: 'Progress ${progress.toStringAsFixed(1)}',
    onChanged: (v) {
      setState(() => progress = v);
      track.progressIndex = v;
    },
  );
}

class LocationDemo extends StatefulWidget {
  const LocationDemo({super.key, this.record = false});
  final bool record;
  @override
  State<LocationDemo> createState() => _LocationDemoState();
}

class _LocationDemoState extends MapDemoState<LocationDemo> {
  GLMapImage? image;
  GLMapTrack? track;
  GLMapTrackData? data;
  GLMapGeoPoint? last;
  late final style = own(GLMapVectorStyle.createStyle('{width:7pt;}'));

  StreamSubscription<Position>? locations;
  int replayIndex = 0;
  int count = 0;
  @override
  String get title => widget.record ? 'GPS Track' : 'User Location';
  @override
  String get api => widget.record
      ? 'Foreground GPS → GLMapTrack'
      : 'Foreground GPS → map position';
  @override
  Future<void> ready(GLMapController controller) async {
    image = own(centeredImage(own(await pinImage(Colors.teal))));
    message('Use GPS or replay sample positions');
  }

  Future<void> update(GLMapGeoPoint p) async {
    if (!mounted) return;
    final point = GLMapPoint.fromGeoPoint(p);
    final pin = image!;
    if (count++ == 0) {
      pin.position = point;
      map!.add(pin);
    }
    final previous = last;
    last = p;
    if (widget.record && previous != null) {
      const color = Color(0xFF2764E1);
      final old = data;
      data = old == null
          ? GLMapTrackData.fromGeoPoints(
              Float64List.fromList([previous.lat, previous.lon, p.lat, p.lon]),
              color: color,
            )
          : old.copyAndAddPoint(point, color);
      old?.dispose();
      final line = track ??= own(GLMapTrack(4));
      line.setData(data, style);
      map!.add(line);
    }
    map!.animate((animation) {
      animation.duration = 0.5;
      pin.position = point;
      map!
        ..mapCenter = point
        ..mapZoom = 15;
    });
    message(
      '${p.lat.toStringAsFixed(5)}, ${p.lon.toStringAsFixed(5)}${widget.record ? ' · $count points' : ''}',
    );
  }

  Future<void> startGps() async {
    await locations?.cancel();
    final stream = await foregroundPositions();
    if (!mounted) return;
    locations = stream.listen(
      (p) => run(() => update(GLMapGeoPoint(p.latitude, p.longitude))),
      onError: (Object error) => message(describeError(error)),
    );
    message('Waiting for GPS…');
  }

  @override
  Widget controls() => Wrap(
    spacing: 8,
    children: [
      button('Use GPS', startGps),
      button(
        'Next sample',
        () => update(sampleLine[(replayIndex++) % sampleLine.length]),
      ),
      button('Stop', () async {
        await locations?.cancel();
        locations = null;
        message('Location updates stopped');
      }),
    ],
  );
  @override
  void dispose() {
    locations?.cancel();
    data?.dispose();
    super.dispose();
  }
}
