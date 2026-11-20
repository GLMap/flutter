# glmap_core

The shared part of the GLMap Flutter packages: `GLMapManager` with SDK
initialization, the list of offline maps, downloads and caches, and the value and
data types the other packages use. Core does not include the map renderer and can
be used without a map widget.

## Installation

Add [glmap_core](https://pub.dev/packages/glmap_core) to your Flutter app:

```sh
flutter pub add glmap_core
```

## Requirements

Flutter 3.47.4+, Dart `^3.13.3`, Android API 24+ and iOS 16.4+.
Android builds also need SDK Platform 35 and NDK 28.2.13676358 for `package:jni`.
The plugin depends on native GLMap Core 2.3.1. Follow the
[Android/iOS host setup](../../README.md#2-configure-the-native-host) before
running your app.

## Initialize and register data

Call `GLMapManager.initialize` after the Flutter binding is ready and before any
other native API. This example uses the dataset bundled in the repository's demo
app:

```dart
import 'package:flutter/widgets.dart';
import 'package:glmap_core/glmap_core.dart';

void initializeMaps() {
  WidgetsFlutterBinding.ensureInitialized();
  GLMapManager.initialize(const String.fromEnvironment('GLMAP_API_KEY'));
  GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, 'assets/Montenegro.vm');
}
```

In another application, declare the dataset in that app's `pubspec.yaml` and use
its asset path; `addDataSet` takes a file path instead. Online services and
downloads require a suitable API key.

## Maps and downloads

`GLMapManager` has the names and members of the native manager. Its calls are
synchronous except where the SDK works asynchronously.

```dart
await GLMapManager.updateMapList();
final map = GLMapManager.mapsAtPoint(
  GLMapPoint.fromGeoPoint(const GLMapGeoPoint(42.4341, 19.26)),
).first;

final finished = GLMapManager.downloadFinished.listen((task) {
  if (task.error case final error?) print(error);
});
GLMapManager.downloadDataSets(map, {GLMapInfoDataSet.map});
```

- `maps`, `mapWithID`, `mapsAtPoint` and `sortMaps` read the map list stored on
  the device; `updateMapList()` refreshes it from the server. A `GLMapInfo` gives
  the localized name, parent and sub maps of a map and the state and sizes of its
  data sets.
- `downloadDataSets` returns `GLMapDownloadTask` objects with `downloaded`,
  `total`, `speed`, `error` and `cancel()`. The streams `downloadStarted`,
  `downloadProgress`, `downloadFinished` and `stateChanged` report every map
  download; cancel subscriptions when their UI is disposed.
- `downloadDataSet` downloads one data set of a bounding box into a file you
  name and returns a `GLMapDataSetDownload` with `progress`, `result` and
  `cancel()`. Register the finished file with `addDataSet`; keeping such files
  and registering them again on the next start is up to the application.
- `vectorTilesAtBBox`, `cacheTiles`, the cache sizes and `drop…Cache()` manage
  the caches of tiles downloaded one by one; `elevationAtPoint` reads downloaded
  elevation data.
- A failed call throws a `GLMapException` with the native error kind and code.
  Cancelling a request makes its `result` fail with the kind `cancelled`; calling
  a member before `initialize` fails with `notInitialized`.
- Objects returned by the manager wrap native objects; `dispose()` them when you
  are done, as with the data objects of this package.

See the [download demos](../../example/lib/demo/download_examples.dart) and
[example guide](../../example/README.md) for complete flows. Add `glmap`,
`glsearch` or `glroute` only when their APIs are needed. Native SDK and map-data
license terms apply in addition to this package's [LICENSE](LICENSE).
