# glroute

Road routing, custom routes, maneuvers and route tracking for Flutter on Android
and iOS. Depends on `glmap_core`, not on the Map or Search packages. Routing runs
without a map widget or renderer.

## Installation

Add [glroute](https://pub.dev/packages/glroute) to your Flutter app:

```sh
flutter pub add glroute
```

## Requirements

Flutter 3.47.4+, Dart `^3.13.3`, Android API 24+ and iOS 16.4+.
Android builds also need SDK Platform 35 and NDK 28.2.13676358 for `package:jni`.
The plugin depends on native GLRoute 2.3.1. Follow the
[Android/iOS host setup](../../README.md#2-configure-the-native-host) before
running your app.

## Request a route

Call `GLMapManager.initialize` first. A `GLRouteRequest` takes the points of the
route and a travel mode, and is answered by the online routing service or by the
routing engine on the device:

```dart
import 'package:glroute/glroute.dart';

Future<GLRoute> cycle(GLMapGeoPoint from, GLMapGeoPoint to) async {
  final request = GLRouteRequest()
    ..addPoint(GLRoutePoint(from))
    ..addPoint(GLRoutePoint(to))
    ..setBicycleWithOptions(CostingOptionsBicycle()..useHills = 0.2);
  try {
    return await request.startOnline();
  } finally {
    request.dispose();
  }
}
```

- `setModeWithDefaultOptions(GLRouteMode)` selects a mode; the setters such as
  `setAutoWithOptions`, `setTruckWithOptions` and `setPedestrianWithOptions` also
  take its costing options. A number left at NaN keeps the default of the
  routing engine. `alternates`, `optimize`, `locale` and `unitSystem` shape the
  answer; `json` shows the request as the routing engine receives it.
- `startOnline()` needs a valid API key and network access. `startOffline(config)`
  needs downloaded navigation data for the points and a configuration of the
  Valhalla routing engine as a JSON text; the demo passes the contents of its
  `assets/valhalla.json`. `GLRouteMode.straight` connects the points with straight
  lines and needs neither.
- `cancel()` stops what the request has started: the pending futures fail with a
  `GLMapException` of kind `cancelled`.
- A `GLRoute` has its `length` in metres, its `duration` in seconds, its legs
  and target points, its `maneuvers` with the texts to show and to speak and the
  lanes of a turn, and `alternates` when the request asked for them.
  `toJSON()` and `GLRoute.fromJSON` store and restore a route.
- `trackData(color)` returns the line of the route as a Core `GLMapTrackData`,
  which a `GLMapTrack` of the Map package draws; `points()` returns it as packed
  coordinates.
- A route owns native memory: `dispose()` it when it is no longer needed. Its
  maneuvers and alternates are released with it.

## Track a route

A `GLRouteTracker` follows a traveller along a route, or along several routes at
once, such as a route with its alternates:

```dart
final tracker = GLRouteTracker(route);

void moved(GLMapGeoPoint location, double bearing) {
  final maneuver = tracker.updateLocation(location, userBearing: bearing);
  if (tracker.onRoute) {
    print('${maneuver?.shortInstruction} in ${tracker.distanceToNextManeuver} m');
    print('${tracker.remainingDistance} m and ${tracker.remainingDuration} s left');
  }
}
```

`progressIndex` is the progress along the line of the route for
`GLMapTrack.progressIndex`, `locationOnRoute` the place of the traveller on it.
Dispose a tracker before its routes.

## Build a custom route

A `GLRouteBuilder` makes a route from lines and instructions of the application,
without a routing engine or a service request:

```dart
GLRoute walk(List<GLMapGeoPoint> path) {
  final builder = GLRouteBuilder()
    ..setLanguage('en')
    ..addTargetPoint(GLRoutePoint(path.first))
    ..addTargetPoint(GLRoutePoint(path.last))
    ..addManeuver(GLManeuverType.start, [
      for (final point in path) GLMapPoint.fromGeoPoint(point),
    ])
    ..setManeuverShortInstruction('Follow the path')
    ..setManeuverTime(600)
    ..addManeuver(GLManeuverType.destination, [
      GLMapPoint.fromGeoPoint(path.last),
    ])
    ..setManeuverShortInstruction('Arrive');
  try {
    return builder.build() ?? (throw StateError('The path is not a route'));
  } finally {
    builder.dispose();
  }
}
```

## Heights

`GLRouteElevation.requestHeightForRoute(route)` asks the online service for the
heights of the points of a route, `requestOfflineHeightForRoute` reads them from
downloaded elevation data. Both store the result in the route, where
`heightData` returns it.

The package does not provide a background navigation service or voice guidance.
See the [routing demos](../../example/lib/demo/routing_examples.dart) for road
routes, foreground GPS and reproducible tracking replay. Native SDK and map-data
license terms apply in addition to this package's [LICENSE](LICENSE).
