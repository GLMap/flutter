import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:glmap/glmap.dart';
import 'package:geolocator/geolocator.dart';

const podgorica = GLMapGeoPoint(42.4341, 19.26);
const townBounds = GLMapBounds(
  south: 42.42,
  west: 19.24,
  north: 42.45,
  east: 19.28,
);
const sampleLine = [
  GLMapGeoPoint(42.428, 19.246),
  GLMapGeoPoint(42.432, 19.249),
  GLMapGeoPoint(42.433, 19.254),
  GLMapGeoPoint(42.438, 19.258),
  GLMapGeoPoint(42.440, 19.269),
];

/// Marker images are looked up by name; clusters carry a `count` tag.
const markerStyle =
    'node{icon-image:"pin";}'
    'node[count]{icon-image:"pin";text:eval(tag("count"));text-color:black;'
    'font-size:13;font-stroke-width:1pt;font-stroke-color:white;}';

String describeError(Object error) => switch (error) {
  PlatformException() => (error.message ?? error.code).split('\n').first,
  GLMapException() => error.message.split('\n').first,
  _ => error.toString().split('\n').first,
};

/// A round pin, 36 logical pixels wide.
Future<GLMapBitmap> pinImage([Color color = const Color(0xFF2764E1)]) async {
  const scale = 2.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);
  canvas.drawCircle(const Offset(18, 18), 17, Paint()..color = Colors.white);
  canvas.drawCircle(const Offset(18, 18), 13, Paint()..color = color);
  final picture = recorder.endRecording();
  final image = await picture.toImage(72, 72);
  try {
    return await GLMapBitmap.fromImage(image, scale: scale);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// A white rounded rectangle to stretch behind balloon texts.
Future<GLMapBitmap> balloonImage() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRRect(
    RRect.fromLTRBR(0, 0, 80, 60, const Radius.circular(12)),
    Paint()..color = Colors.white,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(80, 60);
  try {
    return await GLMapBitmap.fromImage(image);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// An image drawn with its center at its position.
GLMapImage centeredImage(GLMapBitmap bitmap, {int drawOrder = 3}) =>
    GLMapImage(drawOrder)
      ..setImage(bitmap)
      ..offset = Offset(bitmap.width / 2, bitmap.height / 2);

GLMapBBox bboxOf(GLMapBounds bounds) => GLMapBBox.fromPoints([
  GLMapPoint.fromGeoPoint(GLMapGeoPoint(bounds.south, bounds.west)),
  GLMapPoint.fromGeoPoint(GLMapGeoPoint(bounds.north, bounds.east)),
]);

String pointGeoJson(List<GLMapGeoPoint> points) => jsonEncode({
  'type': 'FeatureCollection',
  'features': [
    for (var i = 0; i < points.length; i++)
      {
        'type': 'Feature',
        'properties': {'name': 'Place ${i + 1}'},
        'geometry': {
          'type': 'Point',
          'coordinates': [points[i].lon, points[i].lat],
        },
      },
  ],
});

/// Latitude, longitude pairs from the longitude, latitude pairs of a route.
Float64List latLon(Float64List lonLat) {
  final result = Float64List(lonLat.length);
  for (var i = 0; i < lonLat.length; i += 2) {
    result[i] = lonLat[i + 1];
    result[i + 1] = lonLat[i];
  }
  return result;
}

/// Routine screen layout only. Each example owns its SDK calls and UI state.
abstract class MapDemoState<T extends StatefulWidget> extends State<T> {
  GLMapController? map;
  String status = '';
  bool busy = false;
  final _mapKey = GlobalKey();
  final _owned = <GLNativeObject>[];
  final _events = <StreamSubscription<GLMapGestureEvent>>[];
  String get title;
  String get api;
  GLMapGeoPoint get center => podgorica;
  double get zoom => 13;
  Future<void> ready(GLMapController controller);
  Future<void> tapped(GLMapGestureEvent tap) async {}
  Future<void> longPressed(GLMapGestureEvent press) async {}

  /// Registers a native object to release with this screen.
  N own<N extends GLNativeObject>(N object) {
    _owned.add(object);
    return object;
  }

  /// Moves the camera so that [box] fills the map widget.
  void fit(GLMapBBox box) {
    final size = _mapKey.currentContext?.size;
    if (size == null || size.isEmpty) return;
    map!
      ..mapCenter = box.center
      ..mapZoom = map!.mapZoomForBBox(box, viewSize: size);
  }

  void flyTo(
    GLMapGeoPoint center,
    double zoom, {
    double duration = 1.5,
    bool fly = true,
  }) => map!.animate((animation) {
    animation
      ..duration = duration
      ..flyToMode = fly ? GLFlyToMode.enabled : GLFlyToMode.disabled;
    map!
      ..mapGeoCenter = center
      ..mapZoom = zoom;
  });

  Widget controls();
  Future<void> run(Future<void> Function() operation) async {
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => status = describeError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) {
    if (mounted) setState(() => status = text);
  }

  Widget button(String label, Future<void> Function() action) =>
      FilledButton.tonal(
        onPressed: map == null || busy ? null : () => run(action),
        child: Text(label),
      );
  @override
  void dispose() {
    for (final subscription in _events) {
      subscription.cancel();
    }
    for (final object in _owned.reversed) {
      object.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(api, style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        Expanded(
          child: GLMap(
            key: _mapKey,
            initialCenter: center,
            initialZoom: zoom,
            onCreated: (controller) {
              map = controller;
              _events
                ..add(controller.onTap.listen((tap) => run(() => tapped(tap))))
                ..add(
                  controller.onLongPress.listen(
                    (press) => run(() => longPressed(press)),
                  ),
                );
              run(() => ready(controller));
            },
          ),
        ),
        SizedBox(
          height: 2,
          child: busy ? const LinearProgressIndicator(minHeight: 2) : null,
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (status.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      status,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                controls(),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

Future<Stream<Position>> foregroundPositions() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw StateError('Enable location services to use GPS.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw StateError('Location permission was not granted.');
  }
  return Geolocator.getPositionStream(
    // Match the native demo's Android LocationManager path, including AOSP
    // devices without Google Play Services and emulator GPS injection.
    locationSettings: defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            forceLocationManager: true,
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 2,
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 2,
          ),
  );
}
