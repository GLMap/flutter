part of 'core.dart';

const _invalidStyle = GLMapException(
  GLMapErrorKind.invalidArgument,
  'Invalid MapCSS style',
);

/// Draw attributes of one object, parsed from a MapCSS declaration block.
class GLMapVectorStyle extends _Native {
  GLMapVectorStyle._(super.native);

  /// Parses a block such as `{width: 4pt; color: red;}`; throws a [GLMapException] on a parse error.
  static GLMapVectorStyle createStyle(String style) {
    if (_android) {
      final text = style.toJString();
      final result = a.GLMapVectorStyle.createStyle(text);
      text.release();
      return GLMapVectorStyle._(result ?? (throw _invalidStyle));
    }
    final (result, error) = _catching(
      () => i.GLMapVectorStyle.createStyle(style.toNSString()),
    );
    if (result != null) return GLMapVectorStyle._(result);
    throw error == null
        ? _invalidStyle
        : _iosError(error, GLMapErrorKind.invalidArgument);
  }
}

/// A MapCSS style sheet: rules select objects by their tags and zoom.
class GLMapVectorCascadeStyle extends _Native {
  GLMapVectorCascadeStyle._(super.native);

  /// Parses a style sheet; throws a [GLMapException] on a parse error.
  static GLMapVectorCascadeStyle createStyle(String style) {
    final parser = GLMapStyleParser(const []);
    try {
      final result = parser.parseNextString(style) ? parser.finish() : null;
      return result ?? (throw parser.error ?? _invalidStyle);
    } finally {
      parser.dispose();
    }
  }
}

/// Where a style parser looks for its style sheet and images.
@immutable
class GLMapResourceLocation {
  /// A directory of Flutter assets.
  const GLMapResourceLocation.asset(String directory)
    : _path = directory,
      _kind = 1;

  /// A directory in the file system.
  const GLMapResourceLocation.path(String directory)
    : _path = directory,
      _kind = 2;
  const GLMapResourceLocation._default() : _path = '', _kind = 0;

  /// The default style bundled with the SDK.
  static const defaultStyle = GLMapResourceLocation._default();

  final String _path;
  final int _kind;
}

/// Parses a MapCSS style from resource locations searched in order.
class GLMapStyleParser extends _Native {
  GLMapStyleParser([
    List<GLMapResourceLocation> locations = const [
      GLMapResourceLocation.defaultStyle,
    ],
  ]) : super(_create(locations));

  static Object _create(List<GLMapResourceLocation> locations) {
    if (_android) {
      final resources = a.GLMapCoreNative$StyleResources();
      for (final location in locations) {
        final path =
            (location._kind == 0 ? 'DefaultStyle.bundle' : location._path)
                .toJString();
        switch (location._kind) {
          case 0:
            resources.addApkDirectory(path);
          case 1:
            resources.addAssetDirectory(path);
          default:
            resources.addDirectory(path);
        }
        path.release();
      }
      final parser = a.GLMapStyleParser(resources);
      resources.release();
      return parser;
    }
    final paths = objc.NSMutableArray();
    for (final location in locations) {
      final path = switch (location._kind) {
        0 => i.GLMapCoreNative.defaultStylePath(),
        1 => i.GLMapCoreNative.pathForAsset(location._path.toNSString()),
        _ => location._path.toNSString(),
      };
      if (path != null) paths.addObject(path);
    }
    return i.GLMapStyleParser.alloc().initWithPaths(paths);
  }

  a.GLMapStyleParser get _a => _n as a.GLMapStyleParser;
  i.GLMapStyleParser get _i => _n as i.GLMapStyleParser;
  GLMapException? _error;

  /// Sets style options such as `{'Theme': 'Dark'}`; [defaultValue] is the state of the options not listed.
  void setOptions(Map<String, String> options, {bool defaultValue = true}) {
    if (_android) {
      final values = {
        for (final entry in options.entries)
          entry.key.toJString(): entry.value.toJString(),
      };
      final map = values.toJMap();
      _a.setOptions(map, defaultValue);
      map.release();
      for (final entry in values.entries) {
        entry.key.release();
        entry.value.release();
      }
    } else {
      final map = objc.NSMutableDictionary();
      for (final entry in options.entries) {
        map.setObject(entry.value.toNSString(), forKey: entry.key.toNSString());
      }
      _i.setOptions(map, defaultValue: defaultValue);
    }
  }

  /// Parses the next piece of a style sheet; false on a parse error, see [error].
  bool parseNextString(String source) {
    if (_android) {
      final text = source.toJString();
      final result = _a.parseNextString(text);
      text.release();
      return result;
    }
    final (result, error) = _catching(
      () => _i.parseNextString(source.toNSString()),
    );
    _store(error);
    return result ?? false;
  }

  /// Returns the style of the pieces parsed so far, or null on a parse error, see [error].
  GLMapVectorCascadeStyle? finish() {
    if (_android) return _style(_a.finish());
    final (result, error) = _catching(_i.finishWithError);
    _store(error);
    return _style(result);
  }

  /// Parses Style.mapcss of the resource locations; null on a parse error, see [error].
  GLMapVectorCascadeStyle? parseFromResources() {
    if (_android) return _style(_a.parseFromResources());
    final (result, error) = _catching(_i.parseFromResourcesWithError);
    _store(error);
    return _style(result);
  }

  /// The last parse error, if any.
  GLMapException? get error {
    if (!_android) return _error;
    final error = _a.error;
    return error == null
        ? null
        : _androidError(error, GLMapErrorKind.invalidArgument);
  }

  void _store(objc.NSError? error) {
    if (error != null) {
      _error = _iosError(error, GLMapErrorKind.invalidArgument);
    }
  }

  static GLMapVectorCascadeStyle? _style(Object? native) =>
      native == null ? null : GLMapVectorCascadeStyle._(native);
}

enum GLUnitSystem { international, imperial, nautical }

/// Preferred languages of map labels and the unit system.
class GLMapLocaleSettings extends _Native {
  /// [localesOrder] lists language codes by priority; `native` stands for the local name.
  GLMapLocaleSettings(
    List<String> localesOrder, {
    GLUnitSystem unitSystem = GLUnitSystem.international,
  }) : localesOrder = List.unmodifiable(localesOrder),
       _unitSystem = unitSystem,
       super(_create(localesOrder, unitSystem));

  GLMapLocaleSettings._(super.native, this.localesOrder, this._unitSystem);

  static Object _create(List<String> order, GLUnitSystem units) {
    if (_android) {
      final names = [for (final name in order) name.toJString()];
      final array = jni.JArray.of(jni.JString.type, names);
      final result = a.GLMapLocaleSettings.new$1(array, units.index);
      array.release();
      for (final name in names) {
        name.release();
      }
      return result;
    }
    return i.GLMapLocaleSettings.alloc().initWithLocalesOrder(
      order.toNSArray(),
      unitSystem: i.GLUnitSystem.fromValue(units.index),
    );
  }

  /// Language codes the SDK has names for.
  static Set<String> get supportedLocales {
    if (_android) {
      final languages = a.GLMapLocaleSettings.supportedLocales;
      final result = {
        for (final language in languages.asDart())
          language!.toDartString(releaseOriginal: true),
      };
      languages.release();
      return result;
    }
    return i.GLMapLocaleSettings.supportedLocales().toDartSet().cast<String>();
  }

  final List<String> localesOrder;
  final GLUnitSystem _unitSystem;
  GLUnitSystem get unitSystem => _unitSystem;
}
