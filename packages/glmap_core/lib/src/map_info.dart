part of 'core.dart';

/// A part of an offline map.
enum GLMapInfoDataSet {
  /// Data to draw the map and to search in it.
  map,

  /// Data to build routes.
  navigation,

  /// Data for terrain, hill shades and contour lines.
  elevation;

  /// Every data set.
  static const all = {map, navigation, elevation};
}

/// The state of a data set of an offline map.
enum GLMapInfoState {
  removed,
  notDownloaded,
  downloaded,
  needUpdate,
  needResume,
  inProgress,
}

int _mask(Set<GLMapInfoDataSet> dataSets) =>
    dataSets.fold(0, (mask, dataSet) => mask | 1 << dataSet.index);

Set<GLMapInfoDataSet> _dataSets(int mask) => {
  for (final dataSet in GLMapInfoDataSet.values)
    if (mask & 1 << dataSet.index != 0) dataSet,
};

/// An offline map of the map list: its place in the list and the state of its data sets.
class GLMapInfo extends _Native {
  GLMapInfo._(super.native);

  a.GLMapInfo get _a => _n as a.GLMapInfo;
  i.GLMapInfo get _i => _n as i.GLMapInfo;

  // Download tasks and other wrappers share the native object, so only the Dart reference is dropped.
  @override
  void dispose() {
    final handle = _handle;
    if (handle == null) return;
    _handle = null;
    if (handle is jni.JObject) {
      handle.release();
    } else {
      _release(handle);
    }
  }

  /// Unique id of the map.
  int get mapID => _android ? _a.mapID : _i.mapID;

  /// ISO 3166-1 alpha-2 code of the country; a region of a country may have none.
  String? get isoCode => _android
      ? _a.isoCode?.toDartString(releaseOriginal: true)
      : _i.isoCode?.toDartString();

  /// Center of the map.
  GLMapGeoPoint get location {
    if (!_android) return _geoI(_i.location);
    final map = _a;
    return GLMapGeoPoint(map.lat, map.lon);
  }

  /// The name in the first language of [settings] the map has a name in.
  String? localizedName(GLMapLocaleSettings settings) => _android
      ? _dart(_a.getLocalizedName(settings._n as a.GLMapLocaleSettings))
      : _i.localizedName(settings._n as i.GLMapLocaleSettings)?.toDartString();

  /// The collection this map belongs to, or null.
  GLMapInfo? get parent {
    final Object? native = _android ? _a.parent : _i.parent;
    return native == null ? null : GLMapInfo._(native);
  }

  /// The maps of a collection; empty for a map with data of its own.
  List<GLMapInfo> get subMaps =>
      _android ? _infosA(_a.maps) : _infosI(_i.subMaps);

  /// Whether the map is a collection of [subMaps], as large countries are.
  bool get isCollection => _android ? _a.isCollection : _i.subMaps.count != 0;

  GLMapInfoState state(GLMapInfoDataSet dataSet) =>
      GLMapInfoState.values[_android
          ? _a.getState(dataSet.index)
          : _i
                .stateForDataSet(i.GLMapInfoDataSet.fromValue(dataSet.index))
                .value];

  /// Whether any of [dataSets] is in [state].
  bool hasState(GLMapInfoState state, Set<GLMapInfoDataSet> dataSets) =>
      _android
      ? _a.hasState(state.index, _mask(dataSets))
      : _i.hasState(
          i.GLMapInfoState.fromValue(state.index),
          inDataSets: _mask(dataSets),
        );

  /// The data sets that are in [state].
  Set<GLMapInfoDataSet> dataSetsWithState(GLMapInfoState state) => _dataSets(
    _android
        ? _a.dataSetsWithState(state.index)
        : _i.dataSetsWithState(i.GLMapInfoState.fromValue(state.index)),
  );

  /// Bytes to download for [dataSets].
  int sizeOnServer(Set<GLMapInfoDataSet> dataSets) => _android
      ? _a.getSizeOnServer(_mask(dataSets))
      : _i.sizeOnServerForDataSets(_mask(dataSets));

  /// Bytes the downloaded [dataSets] take on the device.
  int sizeOnDisk(Set<GLMapInfoDataSet> dataSets) => _android
      ? _a.getSizeOnDisk(_mask(dataSets))
      : _i.sizeOnDiskForDataSets(_mask(dataSets));

  /// Bytes the unfinished downloads of [dataSets] take on the device.
  int tempSizeOnDisk(Set<GLMapInfoDataSet> dataSets) => _android
      ? _a.getTempSize(_mask(dataSets))
      : _i.tempSizeOnDiskForDataSets(_mask(dataSets));

  /// Distance from [point] to the border of the map in internal map units; 0 inside the map.
  double distanceFromBorder(GLMapPoint point) {
    if (!_android) return _i.distanceFromBorder(_iPoint(point));
    final value = _aPoint(point);
    final result = _a.distanceToMapBorders(value);
    value.release();
    return result;
  }

  /// The borders of the map as one polygon object, or null when they are not known.
  GLMapVectorObject? getPolygons() {
    final Object? native = _android ? _a.polygons : _i.getPolygons();
    return native == null ? null : GLMapVectorObject._(native);
  }
}

List<GLMapInfo> _infosA(jni.JArray<a.GLMapInfo?>? array) {
  if (array == null) return [];
  final result = [
    for (var n = 0; n < array.length; n++) GLMapInfo._(array[n]!),
  ];
  array.release();
  return result;
}

List<GLMapInfo> _infosI(objc.NSArray? array) => [
  if (array != null)
    for (var n = 0; n < array.count; n++) GLMapInfo._(array.objectAtIndex(n)),
];

/// A download of one data set of an offline map.
class GLMapDownloadTask extends _Native {
  GLMapDownloadTask._(super.native);

  a.GLMapDownloadTask get _a => _n as a.GLMapDownloadTask;
  i.GLMapDownloadTask get _i => _n as i.GLMapDownloadTask;

  GLMapInfo get map => GLMapInfo._(_android ? _a.map : _i.map);

  GLMapInfoDataSet get dataSet =>
      GLMapInfoDataSet.values[_android ? _a.dataSet : _i.dataSet.value];

  /// Bytes to download.
  int get total => _android ? _a.total : _i.total;

  /// Bytes downloaded so far.
  int get downloaded => _android ? _a.downloaded : _i.downloaded;

  /// Bytes per second.
  double get speed => _android ? _a.speed : _i.speed;

  /// Why the task failed, or null. Set when the task has finished.
  GLMapException? get error {
    if (_android) {
      final error = _a.error;
      return error == null ? null : _androidError(error);
    }
    final error = _i.error;
    return error == null ? null : _iosError(error);
  }

  bool get isCancelled => _android ? _a.cancelled : _i.isCancelled;

  /// The server the data comes from, when known.
  String? get serverID => _android
      ? _a.serverID?.toDartString(releaseOriginal: true)
      : _i.serverID?.toDartString();

  void cancel() => _android ? _a.cancel() : _i.cancel();
}

List<GLMapDownloadTask> _tasksA(jni.JList<a.GLMapDownloadTask?>? list) {
  if (list == null) return [];
  final result = [
    for (var n = 0, count = list.size(); n < count; n++)
      GLMapDownloadTask._(list.get(n)!),
  ];
  list.release();
  return result;
}

List<GLMapDownloadTask> _tasksI(objc.NSArray? array) => [
  if (array != null)
    for (var n = 0; n < array.count; n++)
      GLMapDownloadTask._(array.objectAtIndex(n)),
];
