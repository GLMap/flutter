import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:integration_test/integration_test.dart';

import 'support.dart' show podgorica, throwsDisposed, throwsGLMap;

const _asset = 'assets/Montenegro.vm';
const _map = {GLMapInfoDataSet.map};

/// Lets queued native callbacks reach the isolate.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 300));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Android converts points in the native library, which the first test loads.
  late final center = GLMapPoint.fromGeoPoint(podgorica);
  late final town = GLMapBBox.fromPoints([
    GLMapPoint.fromGeoPoint(const GLMapGeoPoint(42.43, 19.25)),
    GLMapPoint.fromGeoPoint(const GLMapGeoPoint(42.44, 19.27)),
  ]);

  testWidgets('members need initialization, which can be repeated', (
    tester,
  ) async {
    try {
      GLMapManager.maps;
      // A suite started again in the same process finds the SDK initialized.
      debugPrint('MANAGER_INIT already initialized');
    } on GLMapException catch (error) {
      expect(error.kind, GLMapErrorKind.notInitialized);
      expect(
        () => GLMapManager.stateChanged,
        throwsGLMap(GLMapErrorKind.notInitialized),
      );
      expect(
        () => GLMapManager.cacheTiles(const [1]),
        throwsGLMap(GLMapErrorKind.notInitialized),
      );
      debugPrint('MANAGER_INIT fresh process');
    }
    const key = String.fromEnvironment('GLMAP_API_KEY');
    GLMapManager.initialize(key);
    GLMapManager.initialize(key);
    expect(GLMapManager.maps, isA<List<GLMapInfo>>());
  });

  testWidgets('tile settings are read back', (tester) async {
    final allowed = GLMapManager.tileDownloadingAllowed;
    GLMapManager.tileDownloadingAllowed = !allowed;
    expect(GLMapManager.tileDownloadingAllowed, !allowed);
    GLMapManager.tileDownloadingAllowed = allowed;
    expect(GLMapManager.tileDownloadingAllowed, allowed);
    final interval = GLMapManager.tileRefreshTimeInterval;
    GLMapManager.tileRefreshTimeInterval = 3600;
    expect(GLMapManager.tileRefreshTimeInterval, 3600);
    GLMapManager.tileRefreshTimeInterval = interval;
    expect(GLMapManager.tileRefreshTimeInterval, interval);
    debugPrint('MANAGER_SETTINGS allowed=$allowed interval=$interval');
  });

  testWidgets('data set files are added, rejected and removed', (tester) async {
    expect(
      () => GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, 'assets/no.vm'),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    final missing = '${Directory.systemTemp.path}/no-such-map.vm';
    expect(
      () => GLMapManager.addDataSet(GLMapInfoDataSet.map, missing),
      throwsA(
        isA<GLMapException>()
            .having((e) => e.kind, 'kind', GLMapErrorKind.system)
            .having((e) => e.code, 'code', 2),
      ),
    );
    // Removing what was never added does nothing.
    GLMapManager.removeDataSet(GLMapInfoDataSet.map, missing);
    GLMapManager.removeAssetDataSet(GLMapInfoDataSet.map, _asset);
    GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, _asset);
    Object duplicate = 'accepted';
    try {
      GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, _asset);
    } on GLMapException catch (error) {
      duplicate = error;
    }
    debugPrint('MANAGER_DATASET second registration: $duplicate');
    GLMapManager.removeAssetDataSet(GLMapInfoDataSet.map, _asset);
    GLMapManager.removeAssetDataSet(GLMapInfoDataSet.map, _asset);
    // A data set can be limited to the area it covers.
    GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, _asset, bbox: town);
    GLMapManager.removeAssetDataSet(GLMapInfoDataSet.map, _asset);
    GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, _asset);
  });

  testWidgets('map list, map infos and download tasks', (tester) async {
    Object update;
    try {
      update = await GLMapManager.updateMapList().timeout(
        const Duration(seconds: 40),
      );
    } on GLMapException catch (error) {
      update = error;
    } on TimeoutException {
      update = 'no answer in 40 s';
    }
    final maps = GLMapManager.maps;
    debugPrint('MANAGER_LIST update=$update maps=${maps.length}');
    expect(GLMapManager.mapWithID(-1), isNull);
    expect(GLMapManager.downloadTasks(-1, GLMapInfoDataSet.all), isEmpty);
    if (maps.isEmpty) {
      // Without a list on the device there is nothing more to read.
      expect(GLMapManager.mapsAtPoint(center), isEmpty);
      debugPrint('MANAGER_INFO skipped: no map list on the device');
      return;
    }

    final locale = GLMapLocaleSettings(['en', 'native']);
    final first = maps.first;
    expect(GLMapManager.mapWithID(first.mapID), first);
    expect(first.hashCode, GLMapManager.mapWithID(first.mapID).hashCode);
    expect(first.localizedName(locale), isNotEmpty);
    expect(first.location.lat, inInclusiveRange(-90, 90));
    expect(first.location.lon, inInclusiveRange(-180, 180));
    expect(first.parent, isNull);
    expect(first.isoCode, anyOf(isNull, isA<String>()));
    for (final dataSet in GLMapInfoDataSet.values) {
      final state = first.state(dataSet);
      expect(first.hasState(state, {dataSet}), isTrue);
      expect(first.dataSetsWithState(state), contains(dataSet));
    }
    expect(
      first.sizeOnServer(GLMapInfoDataSet.all),
      greaterThanOrEqualTo(first.sizeOnServer(_map)),
    );
    expect(first.sizeOnDisk(GLMapInfoDataSet.all), greaterThanOrEqualTo(0));
    expect(first.tempSize(GLMapInfoDataSet.all), greaterThanOrEqualTo(0));

    final collections = maps.where((map) => map.isCollection).toList();
    if (collections.isNotEmpty) {
      final parts = collections.first.subMaps;
      expect(parts, isNotEmpty);
      expect(parts.first.parent, collections.first);
      expect(GLMapManager.mapWithID(parts.first.mapID), parts.first);
    }
    for (final map in maps.where((map) => !map.isCollection).take(1)) {
      expect(map.subMaps, isEmpty);
    }

    final here = GLMapManager.mapsAtPoint(center);
    expect(here, isNotEmpty);
    expect(here.first.distanceFromBorder(center), 0);
    final borders = here.first.getPolygons();
    expect(borders?.type, GLMapVectorObjectType.polygon);
    borders?.dispose();
    final sorted = [...maps];
    GLMapManager.sortMaps(sorted, center);
    expect(sorted.toSet(), maps.toSet());
    final distances = [
      for (final map in sorted) map.distanceFromBorder(center),
    ];
    expect(distances, [...distances]..sort());
    debugPrint(
      'MANAGER_INFO maps=${maps.length} collections=${collections.length} here=${here.first.localizedName(locale)}',
    );

    // A download without a key cannot succeed, but it has to start, report and end.
    final target = [...collections.expand((map) => map.subMaps), ...maps]
        .firstWhere(
          (map) =>
              !map.isCollection &&
              map.hasState(GLMapInfoState.notDownloaded, _map),
        );
    final started = <GLMapDownloadTask>[], progress = <GLMapDownloadTask>[];
    final finished = Completer<GLMapDownloadTask>();
    final states = <GLMapInfo>[];
    final subscriptions = <StreamSubscription<Object>>[
      GLMapManager.stateChanged.listen(states.add),
      GLMapManager.downloadStarted.listen(started.add),
      GLMapManager.downloadProgress.listen(progress.add),
      GLMapManager.downloadFinished.listen((task) {
        if (!finished.isCompleted) finished.complete(task);
      }),
    ];
    final tasks = GLMapManager.downloadDataSets(target, _map);
    expect(tasks, hasLength(1));
    final task = tasks.single;
    expect(task.map, target);
    expect(task.dataSet, GLMapInfoDataSet.map);
    expect(task.downloaded, greaterThanOrEqualTo(0));
    expect(task.total, greaterThanOrEqualTo(0));
    expect(task.speed, isA<double>());
    expect(task.serverID, anyOf(isNull, isA<String>()));
    // Asking again returns the running task.
    expect(GLMapManager.downloadDataSets(target, _map).single, task);
    expect(GLMapManager.downloadTasks(target.mapID, _map).single, task);
    expect(
      GLMapManager.downloadTasks(target.mapID, {GLMapInfoDataSet.elevation}),
      isEmpty,
    );
    task.cancel();
    final ended = await finished.future.timeout(const Duration(seconds: 60));
    await _settle();
    expect(ended, task);
    expect(started, contains(task));
    expect(ended.isCancelled, isTrue);
    debugPrint(
      'MANAGER_TASK map=${target.localizedName(locale)} error=${ended.error} started=${started.length} progress=${progress.length} states=${states.length}',
    );
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    GLMapManager.cancelAllDownloads();
    GLMapManager.deleteDataSets(target, _map);
    final id = target.mapID;
    expect(GLMapManager.downloadTasks(id, _map), isEmpty);
    // The task keeps its map when the wrapper it was started with is released.
    target.dispose();
    expect(task.map.mapID, id);
    task.dispose();
    task.dispose();
    expect(() => task.total, throwsDisposed);

    first.dispose();
    first.dispose();
    expect(() => first.mapID, throwsDisposed);
    // Another wrapper of the same map keeps working.
    expect(maps.first.isDisposed, isTrue);
    expect(GLMapManager.maps.first.mapID, isNot(0));
    locale.dispose();
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('event streams attach to and detach from the SDK', (
    tester,
  ) async {
    for (var round = 0; round < 2; round++) {
      final subscriptions = <StreamSubscription<Object>>[
        GLMapManager.stateChanged.listen((_) {}),
        GLMapManager.downloadStarted.listen((_) {}),
        GLMapManager.downloadProgress.listen((_) {}),
        GLMapManager.downloadFinished.listen((_) {}),
      ];
      await _settle();
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    }
    GLMapManager.cancelAllDownloads();
  });

  testWidgets('an area download reports, can be cancelled and settles', (
    tester,
  ) async {
    final path =
        '${Directory.systemTemp.path}/manager-${DateTime.now().microsecondsSinceEpoch}.part';
    expect(
      () => GLMapManager.downloadDataSet(
        GLMapInfoDataSet.map,
        path,
        GLMapBBox.empty,
      ),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    final download = GLMapManager.downloadDataSet(
      GLMapInfoDataSet.map,
      path,
      town,
    );
    final events = <GLMapDownloadProgress>[];
    var closed = false;
    download.progress.listen(events.add, onDone: () => closed = true);
    download.cancel();
    final outcome = await download.result
        .then<Object?>((_) => null, onError: (Object error) => error)
        .timeout(const Duration(seconds: 60));
    await _settle();
    // Without a key the download is refused or cancelled; it must not hang.
    expect(outcome, anyOf(isNull, isA<GLMapException>()));
    expect(closed, isTrue);
    download.cancel();
    debugPrint('MANAGER_AREA outcome=$outcome events=${events.length}');
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('tile ids, caches and tile caching requests', (tester) async {
    final tiles = GLMapManager.vectorTilesAtBBox(town);
    expect(tiles, isNotEmpty);
    expect(tiles.toSet(), hasLength(tiles.length));
    // Tiles of the first zooms come with the SDK and never count as missing.
    final missing = GLMapManager.notCachedVectorTilesAtBBox(town);
    expect(tiles.toSet().containsAll(missing), isTrue);
    final vector = GLMapManager.vectorTileCacheSize;
    final elevation = GLMapManager.elevationCacheSize;
    expect(vector, greaterThanOrEqualTo(0));
    expect(elevation, greaterThanOrEqualTo(0));
    GLMapManager.dropVectorTileCache();
    GLMapManager.dropElevationCache();
    expect(GLMapManager.vectorTileCacheSize, lessThanOrEqualTo(vector));
    expect(GLMapManager.elevationCacheSize, lessThanOrEqualTo(elevation));

    final none = GLMapManager.cacheTiles(const []);
    await none.result.timeout(const Duration(seconds: 5));
    expect(await none.progress.isEmpty, isTrue);

    final request = GLMapManager.cacheTiles(tiles.take(3).toList());
    var closed = false;
    request.progress.listen((_) {}, onDone: () => closed = true);
    request.cancel();
    request.cancel();
    await expectLater(request.result, throwsGLMap(GLMapErrorKind.cancelled));
    await _settle();
    expect(closed, isTrue);
    debugPrint(
      'MANAGER_TILES tiles=${tiles.length} missing=${missing.length} vectorCache=$vector elevationCache=$elevation',
    );
  });

  testWidgets('elevation is not a number where the device has no data', (
    tester,
  ) async {
    // The middle of the South Pacific, far from any data a test may have left.
    const nowhere = GLMapGeoPoint(-48.87, -123.39);
    expect(GLMapManager.elevationAtPoint(nowhere), isNaN);
    expect(
      await GLMapManager.elevationAtPointAsync(nowhere)
          .timeout(const Duration(seconds: 30)),
      isNaN,
    );
  });
}
