# Source guide

## Package layout

| Directory | Responsibility |
| --- | --- |
| `packages/glmap_core/` | SDK initialization, datasets, downloads and shared types |
| `packages/glmap/` | Map widget, camera, gestures, vectors and drawing handles |
| `packages/glsearch/` | Search requests, the offline search engine and map-object queries |
| `packages/glroute/` | Route requests, routes and maneuvers, custom routes and route tracking |
| `example/lib/demo/` | Runnable examples of the public Flutter API |
| `example/integration_test/` | Native API and lifecycle integration tests |
| `tests/results/` | Recorded verification summaries and evidence |

Each package exposes its public Dart API from `lib/<package>.dart` and keeps
the classes behind it in `lib/src/`, beside the generated bindings of the
native SDK. The native helpers of a package are in `android/src/main/java/`
and under `ios/<package>/Sources/`. No package has message channels.

The native dependency baseline is recorded in [native-sdk.json](native-sdk.json).
See the [requirements](README.md#requirements) for supported platforms and the
[host setup](README.md#2-configure-the-native-host) for native dependency
configuration. Native SDK source and binaries are not part of the Flutter
workspace.

## Dependency boundaries and lifetime

Core is the only shared package dependency. Map does not import Search or Route,
and both services must work without a map widget.

- Search queries a displayed map through a Core `GLMapViewState`, which the Map
  package hands out, so it does not depend on the Map package.
- Map draws a route from the Core `GLMapTrackData` that `GLRoute.trackData`
  returns; it does not depend on the Route package.
- A `GLMapController` is owned by its map widget. Removal must settle pending
  operations and reject subsequent use. Draw objects and data objects are owned
  by the code that created them and are released with `dispose()`.
- `captureState()` returns a snapshot, not an object that follows future camera
  changes. Await a camera command before capturing when ordering matters.
- A `GLSearchRequest`, a `GLSearch` and a `GLRouteRequest` have `cancel()`; their
  pending futures then fail with a `GLMapException` of kind `cancelled`. Callers
  should handle completion or failure even after cancellation.
- A `GLRoute` owns its maneuvers and alternates and releases them with
  `dispose()`. Dispose a `GLRouteTracker` before the routes it follows.

Swift implementation targets use distinct names such as `GlobusMapFlutter`.
Small Objective-C registration targets expose Flutter's module names without
colliding with native SDK modules on case-insensitive filesystems. Keep these
registration targets separate when updating iOS bridges. Dart calls the native
SDK through generated JNI and Objective-C bindings and finds the native map view
of a platform view in the plugin's registry. Dart, Android and iOS use the
platform-view identifier `software.globus.glmap/view`. Native callbacks reach
Dart through adapters in each package's helper class (`GLMapCoreNative`,
`GLMapNative`, `GLSearchNative`, `GLSearchFlutterNative`, `GLRouteNative` and
`GLRouteFlutterNative`), which also hold what needs the application context or a
value returned on a background thread.

## Change the API

1. Update the public Dart class in `lib/src/` of the owning package.
2. When it needs a native member the bindings lack, add the member to the class
   lists in `scripts/generate_bindings.dart`, or to the native helper of the
   package when Dart cannot call the SDK member itself, and regenerate from the
   repository root:

   ```sh
   dart run scripts/generate_bindings.dart
   ```

3. Keep Android and iOS in step: a member exists only when both native SDKs
   provide it. Generated binding types are implementation details, not the
   public Dart API.
4. Add an example or test covering the behavior, including error handling,
   cancellation and disposal where relevant.
5. From the repository root, run `flutter analyze` and
   `python3 scripts/check-modules.py`, then the relevant Android and iOS suites
   covered by `example/integration_test/` and the native tests in `example/`.

Commit the regenerated bindings with the change that needs them. Do not edit
generated bindings by hand. Native dependency changes require renewed API and
lifecycle validation on both platforms.
