## Unreleased

- Pin the released native GLRoute 2.3.1 artifacts on Android and iOS.
- Replace the `GLRouteSDK.route` and `buildRoute` facade with the classes of the
  native SDK: `GLRouteRequest` with every travel mode, costing options,
  `startOnline()`, `startOffline()` and `cancel()`; `GLRoute` with legs, target
  points, `GLRouteManeuver` objects, alternates, track data and JSON;
  `GLRouteTracker`, `GLRouteElevation` and `GLRouteBuilder`.
- Call the native SDK directly; Android builds need the NDK of `package:jni`.

## 0.1.0-beta.1

- Pin the released native GLRoute 2.2.0 artifacts on Android and iOS; rebuild
  the native app and initialize Core before using Route.

- Add online/offline road routing for car, bicycle and pedestrian modes.
- Support custom-route construction, route tracking and maneuver state.
- Expose cancellable route requests and explicit release of native route state.
- Depend only on `glmap_core`; routing works without a map renderer.
