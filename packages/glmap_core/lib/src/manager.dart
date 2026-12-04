part of 'core.dart';

/// The offline maps, downloads and caches of the SDK. Call [initialize] before anything else.
///
/// All members must be used from the main isolate.
abstract final class GLMapManager {
  static bool _ready = false;

  static void _check() {
    if (_ready) return;
    final ready = _android
        ? a.GLMapCoreNative.isInitialized
        : i.GLMapCoreNative.isActivated();
    if (!ready) {
      throw const GLMapException(
        GLMapErrorKind.notInitialized,
        'Call GLMapManager.initialize first',
      );
    }
    _ready = true;
  }

  static bool get _onAndroid {
    _check();
    return _android;
  }

  static i.GLMapManager get _i => i.GLMapManager.getSharedManager();

  /// Initializes the SDK. An empty [apiKey] allows offline use only; calling again changes the key.
  static void initialize(String apiKey) {
    final bool result;
    if (_android) {
      final key = apiKey.toJString();
      result = a.GLMapCoreNative.initialize(key);
      key.release();
    } else {
      result = i.GLMapCoreNative.activateWithApiKey(apiKey.toNSString());
    }
    if (!result) {
      throw const GLMapException(
        GLMapErrorKind.system,
        'GLMap initialization failed',
      );
    }
    _ready = true;
  }

  /// Whether the map may download tiles that are not in an offline data set.
  static bool get tileDownloadingAllowed => _onAndroid
      ? a.GLMapManager.GetTileDownloadingAllowed()
      : _i.tileDownloadingAllowed;
  static set tileDownloadingAllowed(bool value) => _onAndroid
      ? a.GLMapManager.SetTileDownloadingAllowed(value)
      : _i.tileDownloadingAllowed = value;

  /// Seconds after which a cached tile is downloaded again; negative keeps it forever.
  static int get tileRefreshTimeInterval => _onAndroid
      ? a.GLMapManager.GetTileRefreshTimeInterval()
      : _i.tileRefreshTimeInterval;
  static set tileRefreshTimeInterval(int value) => _onAndroid
      ? a.GLMapManager.SetTileRefreshTimeInterval(value)
      : _i.tileRefreshTimeInterval = value;

  // Map list.

  /// The top level of the map list stored on the device; empty until [updateMapList] has succeeded once.
  static List<GLMapInfo> get maps => _onAndroid
      ? _infosA(a.GLMapManager.GetCachedMapList())
      : _infosI(_i.cachedMapList());

  /// The map or sub map with [mapID], or null.
  static GLMapInfo? mapWithID(int mapID) {
    final Object? native = _onAndroid
        ? a.GLMapManager.GetMapWithID(mapID)
        : _i.cachedMaps()?.objectForKey(mapID.toNSNumber());
    return native == null ? null : GLMapInfo._(native);
  }

  /// The maps whose borders hold [point].
  static List<GLMapInfo> mapsAtPoint(GLMapPoint point) {
    if (!_onAndroid) return _infosI(_i.mapsAtPoint(_iPoint(point)));
    final value = _aPoint(point);
    final maps = a.GLMapManager.MapsAtPoint(value);
    value.release();
    return _infosA(maps);
  }

  /// Sorts [maps] in place by the distance from [point] to their borders.
  static void sortMaps(List<GLMapInfo> maps, GLMapPoint point) {
    final byID = {for (final map in maps) map.mapID: map};
    if (_onAndroid) {
      final array = jni.JArray.of(a.GLMapInfo.type, [
        for (final map in maps) map._a,
      ]);
      final value = _aPoint(point);
      a.GLMapManager.SortMaps(array, value);
      value.release();
      for (var n = 0; n < maps.length; n++) {
        final map = array[n];
        maps[n] = byID[map.mapID]!;
        map.release();
      }
      array.release();
    } else {
      final array = objc.NSMutableArray();
      for (final map in maps) {
        array.addObject(map._i);
      }
      _i.sortMaps(array, fromPoint: _iPoint(point));
      for (var n = 0; n < maps.length; n++) {
        maps[n] = byID[i.GLMapInfo.as(array.objectAtIndex(n)).mapID]!;
      }
    }
  }

  /// Downloads the map list when the server has a newer one; true when [maps] changed.
  static Future<bool> updateMapList() {
    final result = Completer<bool>();
    void complete(bool updated, GLMapException? error) {
      if (result.isCompleted) return;
      error == null ? result.complete(updated) : result.completeError(error);
    }

    if (_onAndroid) {
      final callback = a.GLMapCoreNative$MapListCallback.implement(
        a.$GLMapCoreNative$MapListCallback(
          call: (updated, error) =>
              complete(updated, error == null ? null : _androidError(error)),
          call$async: true,
        ),
      );
      a.GLMapCoreNative.updateMapList(callback);
      callback.release();
    } else {
      _i.updateMapListWithCompletionBlock(
        i.ObjCBlock_ffiVoid_NSArray_bool_NSError.listener(
          (maps, updated, error) =>
              complete(updated, error == null ? null : _iosError(error)),
        ),
      );
    }
    return result.future;
  }

  // Map downloads.

  /// Starts downloading [dataSets] of [map]. Returns their tasks, also the ones that were running already.
  static List<GLMapDownloadTask> downloadDataSets(
    GLMapInfo map,
    Set<GLMapInfoDataSet> dataSets,
  ) => _onAndroid
      ? _tasksA(a.GLMapManager.DownloadDataSets(map._a, _mask(dataSets)))
      : _tasksI(_i.downloadDataSets(_mask(dataSets), forMap: map._i));

  /// Deletes the downloaded [dataSets] of [map].
  static void deleteDataSets(GLMapInfo map, Set<GLMapInfoDataSet> dataSets) =>
      _onAndroid
      ? a.GLMapManager.DeleteDataSets(map._a, _mask(dataSets))
      : _i.deleteDataSets(_mask(dataSets), forMap: map._i);

  /// The running downloads of [dataSets] of the map with [mapID].
  static List<GLMapDownloadTask> downloadTasks(
    int mapID,
    Set<GLMapInfoDataSet> dataSets,
  ) {
    if (_onAndroid) {
      return _tasksA(a.GLMapManager.getDownloadTasks(mapID, _mask(dataSets)));
    }
    final map = _i.cachedMaps()?.objectForKey(mapID.toNSNumber());
    return map == null
        ? []
        : _tasksI(
            _i.downloadTasksForMap(
              i.GLMapInfo.as(map),
              dataSets: _mask(dataSets),
            ),
          );
  }

  /// Cancels every running map download.
  static void cancelAllDownloads() => _onAndroid
      ? a.GLMapManager.CancelAllDownloads()
      : _i.cancelAllDownloads();

  static final _states = _events<GLMapInfo>();
  static final _tasks = [
    for (var event = 0; event < 3; event++) _events<GLMapDownloadTask>(),
  ];
  static Object? _listener;

  static StreamController<T> _events<T>() =>
      StreamController<T>.broadcast(onListen: _listen, onCancel: _listen);

  /// A map whose data set changed its state.
  static Stream<GLMapInfo> get stateChanged => _stream(_states);

  /// A map download that has started.
  static Stream<GLMapDownloadTask> get downloadStarted => _stream(_tasks[0]);

  /// A map download whose progress changed.
  static Stream<GLMapDownloadTask> get downloadProgress => _stream(_tasks[1]);

  /// A map download that has ended; see [GLMapDownloadTask.error].
  static Stream<GLMapDownloadTask> get downloadFinished => _stream(_tasks[2]);

  static Stream<T> _stream<T>(StreamController<T> events) {
    _check();
    return events.stream;
  }

  // Keeps one native listener while any of the event streams is listened to.
  static void _listen() {
    final wanted =
        _states.hasListener || _tasks.any((events) => events.hasListener);
    final listener = _listener;
    if (wanted == (listener != null)) return;
    if (listener is jni.JObject) {
      a.GLMapCoreNative.removeStateListener(listener);
      listener.release();
      _listener = null;
    } else if (listener is objc.ObjCObject) {
      i.GLMapCoreNative.removeObserver(listener);
      _listener = null;
    } else if (_android) {
      final events = a.GLMapCoreNative$StateEvents.implement(
        a.$GLMapCoreNative$StateEvents(
          stateChanged: (map) {
            if (map != null) _states.add(GLMapInfo._(map));
          },
          stateChanged$async: true,
          downloadTask: (event, task) {
            if (task != null) _tasks[event].add(GLMapDownloadTask._(task));
          },
          downloadTask$async: true,
        ),
      );
      _listener = a.GLMapCoreNative.addStateListener(events);
      events.release();
    } else {
      _listener = i.GLMapCoreNative.observeStates(
        i.ObjCBlock_ffiVoid_GLMapInfo.listener(
          (map) => _states.add(GLMapInfo._(map)),
        ),
        tasks: i.ObjCBlock_ffiVoid_NSInteger_GLMapDownloadTask.listener(
          (event, task) => _tasks[event].add(GLMapDownloadTask._(task)),
        ),
      );
    }
  }

  // Data sets in files.

  /// Adds a data set file, such as a map shipped with the application; [bbox] is the area it covers, when known.
  static void addDataSet(
    GLMapInfoDataSet dataSet,
    String path, {
    GLMapBBox? bbox,
  }) {
    if (_onAndroid) {
      // The Android SDK accepts any path; iOS reports a missing file as ENOENT.
      if (!File(path).existsSync()) {
        throw GLMapException(
          GLMapErrorKind.system,
          'No such file: $path',
          code: 2,
        );
      }
      final file = path.toJString();
      final box = bbox == null ? null : _aBBox(bbox);
      final added = a.GLMapManager.AddDataSet(
        dataSet.index,
        box,
        file,
        null,
        null,
      );
      file.release();
      box?.release();
      if (!added) {
        throw GLMapException(
          GLMapErrorKind.system,
          'Cannot add the data set $path',
        );
      }
    } else {
      final error = i.GLMapCoreNative.addDataSet(
        i.GLMapInfoDataSet.fromValue(dataSet.index),
        path: path.toNSString(),
        bbox: _iBBox(bbox ?? GLMapBBox.empty),
      );
      if (error != null) throw _iosError(error);
    }
  }

  /// Removes a data set added with [addDataSet]; its file may be deleted afterwards.
  static void removeDataSet(GLMapInfoDataSet dataSet, String path) {
    if (_onAndroid) {
      final file = path.toJString();
      a.GLMapManager.RemoveDataSet(dataSet.index, file);
      file.release();
    } else {
      _i.removeDataSet(
        i.GLMapInfoDataSet.fromValue(dataSet.index),
        path: path.toNSString(),
      );
    }
  }

  /// Adds a data set that is a Flutter asset. On Android the asset is first copied out of the application package.
  static void addAssetDataSet(
    GLMapInfoDataSet dataSet,
    String asset, {
    GLMapBBox? bbox,
  }) => addDataSet(dataSet, _assetPath(asset, true), bbox: bbox);

  /// Removes a data set added with [addAssetDataSet].
  static void removeAssetDataSet(GLMapInfoDataSet dataSet, String asset) =>
      removeDataSet(dataSet, _assetPath(asset, false));

  static String _assetPath(String asset, bool copy) {
    _check();
    final String? path;
    if (_android) {
      final name = asset.toJString();
      path = a.GLMapCoreNative.assetFile(
        name,
        copy,
      )?.toDartString(releaseOriginal: true);
      name.release();
    } else {
      path = i.GLMapCoreNative.pathForAsset(asset.toNSString())?.toDartString();
    }
    return path ??
        (throw GLMapException(
          GLMapErrorKind.invalidArgument,
          'Cannot read the asset $asset',
        ));
  }

  /// Downloads [dataSet] of the area [bbox] into the file [path]. Add the finished file with [addDataSet].
  static GLMapDataSetDownload downloadDataSet(
    GLMapInfoDataSet dataSet,
    String path,
    GLMapBBox bbox,
  ) {
    _check();
    if (bbox.size.x <= 0 || bbox.size.y <= 0) {
      throw const GLMapException(
        GLMapErrorKind.invalidArgument,
        'The area to download is empty',
      );
    }
    return GLMapDataSetDownload._(dataSet, path, bbox);
  }

  // Tile and elevation caches.

  /// Size in bytes of the cache of downloaded vector tiles.
  static int get vectorTileCacheSize => _onAndroid
      ? a.GLMapManager.GetVectorTileCacheSize()
      : _i.vectorTileCacheSize;

  static void dropVectorTileCache() => _onAndroid
      ? a.GLMapManager.DropVectorTileCache()
      : _i.dropVectorTileCache();

  /// Size in bytes of the cache of downloaded elevation tiles.
  static int get elevationCacheSize => _onAndroid
      ? a.GLMapManager.GetElevationCacheSize()
      : _i.elevationCacheSize;

  static void dropElevationCache() => _onAndroid
      ? a.GLMapManager.DropElevationCache()
      : _i.dropElevationCache();

  /// Ids of the vector tiles that [bbox] holds or touches.
  static List<int> vectorTilesAtBBox(GLMapBBox bbox) {
    if (!_onAndroid) return _tilesI(_i.vectorTilesAtBBox(_iBBox(bbox)));
    final box = _aBBox(bbox);
    final tiles = a.GLMapManager.VectorTilesAtBBox(box);
    box.release();
    return _tilesA(tiles);
  }

  /// The tiles of [vectorTilesAtBBox] that are not in the cache.
  static List<int> notCachedVectorTilesAtBBox(GLMapBBox bbox) {
    if (!_onAndroid) {
      return _tilesI(_i.notCachedVectorTilesAtBBox(_iBBox(bbox)));
    }
    final box = _aBBox(bbox);
    final tiles = a.GLMapManager.NotCachedVectorTilesAtBBox(box);
    box.release();
    return _tilesA(tiles);
  }

  static List<int> _tilesA(jni.JLongArray? tiles) {
    if (tiles == null) return [];
    final result = tiles.getRange(0, tiles.length).toList();
    tiles.release();
    return result;
  }

  static List<int> _tilesI(objc.NSArray tiles) => [
    for (var n = 0; n < tiles.count; n++)
      objc.NSNumber.as(tiles.objectAtIndex(n)).longLongValue,
  ];

  /// Downloads the vector [tiles] that are not in the cache yet.
  static GLMapTileCacheRequest cacheTiles(List<int> tiles) {
    _check();
    return GLMapTileCacheRequest._(tiles);
  }

  // Elevation.

  /// Elevation in metres at [point] from the data on the device; NaN where there is none.
  static double elevationAtPoint(GLMapGeoPoint point) => _onAndroid
      ? a.GLMapManager.ElevationAtPoint(point.lat, point.lon)
      : _i.elevationAtPoint(_iGeo(point));

  /// [elevationAtPoint] read on a background thread.
  static Future<double> elevationAtPointAsync(GLMapGeoPoint point) {
    final result = Completer<double>();
    void complete(double value) {
      if (!result.isCompleted) result.complete(value);
    }

    if (_onAndroid) {
      final callback = a.GLMapCoreNative$FloatCallback.implement(
        a.$GLMapCoreNative$FloatCallback(call: complete, call$async: true),
      );
      a.GLMapCoreNative.elevationAtPoint(point.lat, point.lon, callback);
      callback.release();
    } else {
      i.GLMapCoreNative.requestElevationAtPoint(
        _iGeo(point),
        completion: i.ObjCBlock_ffiVoid_ffiFloat.listener(complete),
      );
    }
    return result.future;
  }
}

/// How far a download is.
@immutable
class GLMapDownloadProgress {
  const GLMapDownloadProgress(this.total, this.downloaded, this.speed);

  /// Bytes to download; 0 while the size is not known.
  final int total;

  /// Bytes downloaded so far.
  final int downloaded;

  /// Bytes per second.
  final double speed;
}

/// A download of a data set for an area, started by [GLMapManager.downloadDataSet].
class GLMapDataSetDownload {
  GLMapDataSetDownload._(
    GLMapInfoDataSet dataSet,
    String path,
    GLMapBBox bbox,
  ) {
    // A caller that only follows the progress does not have to handle the result.
    _result.future.ignore();
    void progress(int total, int downloaded, double speed) {
      if (!_progress.isClosed) {
        _progress.add(GLMapDownloadProgress(total, downloaded, speed));
      }
    }

    if (_android) {
      final events = a.GLMapCoreNative$DownloadEvents.implement(
        a.$GLMapCoreNative$DownloadEvents(
          progress: progress,
          progress$async: true,
          finished: (error) =>
              _finish(error == null ? null : _androidError(error)),
          finished$async: true,
        ),
      );
      final file = path.toJString();
      final box = _aBBox(bbox);
      _id = a.GLMapCoreNative.downloadDataSet(dataSet.index, file, box, events);
      file.release();
      box.release();
      events.release();
    } else {
      _id = GLMapManager._i.downloadDataSet(
        i.GLMapInfoDataSet.fromValue(dataSet.index),
        path: path.toNSString(),
        bbox: _iBBox(bbox),
        progress: i.ObjCBlock_ffiVoid_NSUInteger_NSUInteger_ffiDouble.listener(
          progress,
        ),
        completion: i.ObjCBlock_ffiVoid_NSError.listener(
          (error) => _finish(error == null ? null : _iosError(error)),
        ),
      );
    }
    // Without a task the SDK may not report anything.
    if (_id == 0) {
      _finish(
        const GLMapException(
          GLMapErrorKind.system,
          'The download could not start',
        ),
      );
    }
  }

  late final int _id;
  final _result = Completer<void>();
  final _progress = StreamController<GLMapDownloadProgress>.broadcast();

  /// Progress events; closes when the download ends.
  Stream<GLMapDownloadProgress> get progress => _progress.stream;

  /// Completes when the file is ready; fails with a [GLMapException], of kind cancelled after [cancel].
  Future<void> get result => _result.future;

  /// Stops the download.
  void cancel() {
    if (_result.isCompleted) return;
    _android
        ? a.GLMapManager.CancelDownloadTask(_id)
        : GLMapManager._i.cancelDownload(_id);
  }

  void _finish(GLMapException? error) {
    if (_result.isCompleted) return;
    error == null ? _result.complete() : _result.completeError(error);
    _progress.close();
  }
}

/// A tile the SDK has tried to cache.
@immutable
class GLMapTileDownloadProgress {
  const GLMapTileDownloadProgress(this.tile, this.error);

  /// The id of the tile.
  final int tile;

  /// Why the tile could not be downloaded, or null when it is in the cache.
  final GLMapException? error;
}

/// Tiles being downloaded into the cache, started by [GLMapManager.cacheTiles].
class GLMapTileCacheRequest {
  GLMapTileCacheRequest._(List<int> tiles) : _remaining = tiles.length {
    _result.future.ignore();
    if (tiles.isEmpty) {
      _finish(null);
      return;
    }
    void report(int tile, GLMapException? error) {
      if (_result.isCompleted) return;
      _progress.add(GLMapTileDownloadProgress(tile, error));
      if (--_remaining == 0) _finish(null);
    }

    if (_android) {
      final callback = a.GLMapCoreNative$TileCallback.implement(
        a.$GLMapCoreNative$TileCallback(
          call: (tile, error) =>
              report(tile, error == null ? null : _androidError(error)),
          call$async: true,
        ),
      );
      final ids = jni.JLongArray(tiles.length)
        ..setRange(0, tiles.length, tiles);
      _native = a.GLMapCoreNative.cacheTiles(ids, callback);
      ids.release();
      callback.release();
    } else {
      final ids = objc.NSMutableArray();
      for (final tile in tiles) {
        ids.addObject(tile.toNSNumber());
      }
      _native = i.GLMapCoreNative.cacheTiles(
        ids,
        progress: i.ObjCBlock_ffiVoid_Uint64_NSError.listener(
          (tile, error) =>
              report(tile, error == null ? null : _iosError(error)),
        ),
      );
    }
  }

  int _remaining;
  Object? _native;
  final _result = Completer<void>();
  final _progress = StreamController<GLMapTileDownloadProgress>.broadcast();

  /// One event per tile; closes after the last tile or after [cancel].
  Stream<GLMapTileDownloadProgress> get progress => _progress.stream;

  /// Completes when every tile has been tried; fails with a [GLMapException] of kind cancelled after [cancel].
  Future<void> get result => _result.future;

  /// Stops downloading; tiles already cached stay.
  void cancel() => _finish(
    const GLMapException(
      GLMapErrorKind.cancelled,
      'Tile caching was cancelled',
    ),
  );

  void _finish(GLMapException? error) {
    if (_result.isCompleted) return;
    error == null ? _result.complete() : _result.completeError(error);
    _progress.close();
    final native = _native;
    _native = null;
    if (native is jni.JObject) {
      if (error != null) a.GLMapCoreNative.cancelTiles(native);
      native.release();
    } else if (native is objc.ObjCObject && error != null) {
      i.GLMapCoreNative.cancelTiles(native);
    }
  }
}
