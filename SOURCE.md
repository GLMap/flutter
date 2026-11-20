# Source guide

## Package layout

| Directory | Responsibility |
| --- | --- |
| `packages/glmap_core/` | SDK initialization, datasets, downloads and shared types |
| `packages/glmap/` | Map widget, camera, gestures, vectors and drawing handles |
| `packages/glsearch/` | Search requests, the offline search engine and map-object queries |
| `packages/glroute/` | Road routing, custom routes and navigation state |
| `example/lib/demo/` | Runnable examples of the public Flutter API |
| `example/integration_test/` | Native API and lifecycle integration tests |
| `tests/results/` | Recorded verification summaries and evidence |

Each package exposes its public Dart API from `lib/<package>.dart`. Route keeps
its channel schema in `pigeons/`, generated Dart channels in `lib/src/`, the
Android bridge implementation in `android/src/main/kotlin/`, and the iOS bridge
implementation under `ios/<package>/Sources/`. Core, Map and Search have no
channels.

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
- Map draws a route from its coordinates as `GLMapTrackData`; it does not depend
  on the Route package.
- A `GLMapController` is owned by its map widget. Removal must settle pending
  operations and reject subsequent use. Draw objects and data objects are owned
  by the code that created them and are released with `dispose()`.
- `captureState()` returns a snapshot, not an object that follows future camera
  changes. Await a camera command before capturing when ordering matters.
- A `GLSearchRequest` and a `GLSearch` have `cancel()`; their pending futures then
  fail with a `GLMapException` of kind `cancelled`. A route call returns a
  `GLMapRequest<T>` with `result` and `cancel()`. Callers should handle completion
  or failure even after cancellation.
- `GLMapRoute` retains native state until `close()`; release it when finished.

Swift implementation targets use distinct names such as `GlobusMapFlutter`.
Small Objective-C registration targets expose Flutter's module names without
colliding with native SDK modules on case-insensitive filesystems. Keep these
registration targets separate when updating iOS bridges. The manager, map,
drawables, data objects and search have no message channels: Dart calls the native
SDK through generated JNI and Objective-C bindings and finds the native map view
of a platform view in the plugin's registry. Dart, Android and iOS use the
platform-view identifier `software.globus.glmap/view`. Native callbacks reach
Dart through adapters in each package's helper class (`GLMapCoreNative`,
`GLMapNative`, `GLSearchNative` and `GLSearchFlutterNative`), which also hold what
needs the application context or a value returned on a background thread.

## Change a channel API

1. Update the public Dart wrapper and the corresponding schema in `pigeons/`.
2. Regenerate bindings from that package's directory. For example:

   ```sh
   cd packages/glroute
   dart run pigeon --input pigeons/route.dart
   dart format lib/src/route.g.dart
   ```

   Run Pigeon from the owning package directory so output paths remain correct.
3. Update both Android and iOS implementations. Generated channel types are
   implementation details, not the public Dart API.
4. Add an example or test covering the behavior, including error handling,
   cancellation and disposal where relevant.
5. From the repository root, run `flutter analyze` and
   `python3 scripts/check-modules.py`, then the relevant Android and iOS suites
   covered by `example/integration_test/` and the native tests in `example/`.

Commit the schema and regenerated Dart/Kotlin/Swift files together. Do not edit
generated bindings by hand. Native dependency changes require renewed API and
lifecycle validation on both platforms.
