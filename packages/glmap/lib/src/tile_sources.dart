part of 'map.dart';

/// A source of map tiles: the base of a map or one of its overlays.
class GLMapTileSource extends _MapNative {
  GLMapTileSource._(super.native);

  // The map keeps calling an attached source, so only the Dart reference is dropped.
  @override
  void dispose() {
    final handle = _handle;
    if (handle == null) return;
    _handle = null;
    if (handle is jni.JObject) {
      handle.release();
    } else {
      GLMapCoreInterop.release(handle);
    }
  }
}

/// GLMap vector tiles: downloaded offline maps and, when allowed, online tiles.
class GLMapVectorTileSource extends GLMapTileSource {
  GLMapVectorTileSource()
    : super._(
        _android
            ? a.GLMapVectorTileSource()
            : i.GLMapVectorTileSource.alloc().init(),
      );
  GLMapVectorTileSource._(super.native) : super._();
}

/// Raster tiles loaded from URL templates with `{x}`, `{y}` and `{z}`; a tile picks its template by position.
class GLMapRasterTileSource extends GLMapTileSource {
  /// [cachePath] is the tile cache database file; without it tiles are not cached.
  GLMapRasterTileSource(List<String> urlTemplates, {String? cachePath})
    : super._(_create(urlTemplates, cachePath));

  static Object _create(List<String> templates, String? cachePath) {
    if (_android) {
      final urls = [for (final url in templates) url.toJString()];
      final array = jni.JArray.of(jni.JString.type, urls);
      final path = cachePath?.toJString();
      final source = a.GLMapFlutterRasterTileSource(array, path);
      array.release();
      path?.release();
      for (final url in urls) {
        url.release();
      }
      return source;
    }
    return i.GLMapFlutterRasterTileSource.alloc().initWithURLTemplates(
          templates.toNSArray(),
          cachePath: cachePath?.toNSString(),
        ) ??
        (throw const GLMapException(
          GLMapErrorKind.invalidArgument,
          'Cannot open the tile cache',
        ));
  }

  a.GLMapRasterTileSource get _a => _n as a.GLMapRasterTileSource;
  i.GLMapRasterTileSource get _i => _n as i.GLMapRasterTileSource;

  /// Tile size in pixels.
  int get tileSize => _android ? _a.tileSize : _i.tileSize;
  set tileSize(int value) =>
      _android ? _a.tileSize = value : _i.tileSize = value;

  /// Bit n is set when the source has tiles of zoom n.
  int get validZoomMask => _android ? _a.validZoomMask : _i.validZoomMask;
  set validZoomMask(int value) =>
      _android ? _a.validZoomMask = value : _i.validZoomMask = value;

  /// Whether tiles of the last valid zoom are stretched for deeper zooms.
  bool get overzoom => _android ? _a.overzoom : _i.overzoom;
  set overzoom(bool value) =>
      _android ? _a.overzoom = value : _i.overzoom = value;

  double get opacity => _android ? _a.opacity : _i.opacity;
  set opacity(double value) =>
      _android ? _a.opacity = value : _i.opacity = value;

  String? get attributionText {
    if (!_android) return _i.attributionText?.toDartString();
    // Android stores no text as an empty one.
    final text = _a.attributionText.toDartString(releaseOriginal: true);
    return text.isEmpty ? null : text;
  }

  set attributionText(String? value) {
    if (_android) {
      final text = (value ?? '').toJString();
      _a.attributionText = text;
      text.release();
    } else {
      _i.attributionText = value?.toNSString();
    }
  }

  /// Seconds after which a cached tile is downloaded again; 0 keeps it forever.
  int get tileRefreshTimeInterval =>
      _android ? _a.tileRefreshTimeInterval : _i.tileRefreshTimeInterval;
  set tileRefreshTimeInterval(int value) => _android
      ? _a.tileRefreshTimeInterval = value
      : _i.tileRefreshTimeInterval = value;

  /// Size of the tile cache in bytes.
  int get cacheSize => _android ? _a.cacheSize() : _i.cacheSize;

  void dropCache() => _android ? _a.dropCache() : _i.dropCache();
}
