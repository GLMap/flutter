# glmap

Native GLMap views for Flutter on Android and iOS: a synchronous camera,
animations, gestures, images, labels, tracks, vector and marker layers.

Depends on `glmap_core`, not on Search or Route. Importing `glmap` also exports
Core's shared types and SDK initialization API.

## Installation

Add [glmap](https://pub.dev/packages/glmap) to your Flutter app:

```sh
flutter pub add glmap
```

## Requirements

Flutter 3.47.4+, Dart `^3.13.3`, Android API 24+ and iOS 16.4+.
Android builds also need SDK Platform 35 and NDK 28.2.13676358 for `package:jni`.
The plugin depends on native GLMap 2.3.1. Follow the
[Android/iOS host setup](../../README.md#2-configure-the-native-host) before
running your app.

## Create a map

Initialize Core before constructing a map:

```dart
import 'package:flutter/material.dart';
import 'package:glmap/glmap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GLMapManager.initialize(const String.fromEnvironment('GLMAP_API_KEY'));
  runApp(MaterialApp(
    home: Scaffold(
      body: GLMap(
        initialCenter: const GLMapGeoPoint(42.4341, 19.26),
        initialZoom: 12,
        onCreated: (map) {
          // Camera values are read and written synchronously.
          map.mapZoom = 13;
          // The block runs at once; the values it sets are animated.
          map.animate((animation) {
            animation.duration = 1;
            map.mapGeoCenter = const GLMapGeoPoint(42.4247, 18.7712);
          });
        },
      ),
    ),
  ));
}
```

Map display requires map data or access to the online service. See the
[demo app](../../example/README.md) for bundled datasets, keys and complete examples.

## Draw on the map

Objects have the names and members of the native SDK. Create them, set their
values and add them to a map:

```dart
final pin = GLMapImage(3)
  ..setImage(GLMapBitmap.decode(pngBytes, scale: 2))
  ..position = GLMapPoint.fromGeoPoint(const GLMapGeoPoint(42.4341, 19.26));
map.add(pin);

final layer = GLMapVectorLayer(1);
map.add(layer);
final objects = GLMapVectorObject.createFromGeoJSON(geoJson);
final style = GLMapVectorCascadeStyle.createStyle('line{width:4pt;color:red;}');
final result = await layer.setVectorObjects(objects, style);
```

## Ownership and behavior

- Calls go straight to the native SDK from the main isolate: getters, setters and
  `animate` are synchronous. Only work that is asynchronous in the SDK returns a
  `Future`: `captureState()`, `captureFrame()` and vector layer updates.
- A `GLMapController` belongs to its widget and stops working when the widget is
  removed: later calls throw a `GLMapException` of kind `disposed`, and pending
  futures settle with that error.
- Objects you create own native memory. `dispose()` releases it and removes a
  drawn object from its map; it is safe to call twice, and any other call after it
  throws.
- `state` and `captureState()` return a `GLMapViewState` snapshot for hit tests.
  It does not follow later camera changes; dispose it after use.
- `setVectorObjects()` reports the SDK's result: `ready`, `superseded`,
  `cancelled` or `failed`. `ready` means the data is installed, not that a frame
  was displayed.
- Display points, sizes and offsets are in logical pixels on both platforms.
- Native code reaches the map view of a controller by its `nativeId`, which is
  unique in the process even with several Flutter engines:
  `GLMapPlugin.mapView(nativeId)` in Kotlin, `[GLMapPlugin mapViewForId:]` in
  Objective-C and Swift.
- `GLSearch.mapObjectNearPoint` of the `glsearch` package takes such a state to
  find the map object under a tap; Search is not an implicit dependency of Map.

See `example/lib/demo/map_examples.dart` and `draw_examples.dart` in the repository
for camera, vector, image, marker, track and location examples. Native SDK and
map-data license terms apply in addition to this package's [LICENSE](LICENSE).
