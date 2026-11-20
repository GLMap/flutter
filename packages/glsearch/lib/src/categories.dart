part of 'search.dart';

/// What an object is, such as a cafe or a hotel. Categories form a tree.
class GLSearchCategory extends _SearchNative {
  GLSearchCategory._(super.native);

  a.GLSearchCategory get _a => _n as a.GLSearchCategory;
  i.GLSearchCategory get _i => _n as i.GLSearchCategory;

  /// The name in the first language of [localeSettings] the category has a name in.
  ///
  /// A category found by [GLSearchCategories.startedWith] returns the name that matched.
  GLMapValue? localizedName(GLMapLocaleSettings localeSettings) =>
      GLMapCoreInterop.value(
        _android
            ? _a.localizedName(_aLocale(localeSettings))
            : _i.localizedName(_iLocale(localeSettings)),
      );

  /// The name of the icon of the category.
  String? get iconName => _text(
    _android
        ? _a.iconName?.toDartString(releaseOriginal: true)
        : _i.iconName?.toDartString(),
  );

  /// The stable identifier, which a [GLSearchRequest] takes.
  String? get identifier => _text(
    _android
        ? _a.identifier?.toDartString(releaseOriginal: true)
        : _i.identifier?.toDartString(),
  );

  static String? _text(String? value) =>
      value == null || value.isEmpty ? null : value;

  GLSearchCategory? get parent {
    final Object? native = _android ? _a.parent : _i.parent;
    return native == null ? null : GLSearchCategory._(native);
  }

  List<GLSearchCategory> get children =>
      _android ? _categoriesA(_a.childs) : _categoriesI(_i.children);

  /// A point object with the tags that define the category.
  GLMapVectorObject get refObject =>
      GLMapCoreInterop.vectorObject(_android ? _a.refObject : _i.refObject);

  /// Stores in [object] this category or the one below it that the tags of [object] match, for [GLSearch.searchCategory].
  void fillObjectCategory(GLMapVectorObject object) => _android
      ? _a.fillObjectCategory(_aObject(object))
      : _i.fillObjectCategory(_iObject(object));

  @override
  bool operator ==(Object other) =>
      other is GLSearchCategory &&
      GLMapCoreInterop.same(_handle, other._handle);

  @override
  int get hashCode => GLMapCoreInterop.hash(_handle);
}

List<GLSearchCategory> _categoriesA(jni.JArray<a.GLSearchCategory?>? array) {
  if (array == null) return [];
  final result = [
    for (var n = 0; n < array.length; n++) GLSearchCategory._(array[n]!),
  ];
  array.release();
  return result;
}

List<GLSearchCategory> _categoriesI(objc.NSArray array) => [
  for (var n = 0; n < array.count; n++)
    GLSearchCategory._(array.objectAtIndex(n)),
];

/// The categories the search knows.
class GLSearchCategories {
  GLSearchCategories._(this._native);
  final Object _native;

  static GLSearchCategories? _shared;

  /// The categories that come with the SDK.
  static GLSearchCategories get shared {
    _check();
    return _shared ??= GLSearchCategories._(
      _android
          ? a.GLSearchCategories.shared
          : i.GLSearchCategories.getSharedCategories(),
    );
  }

  a.GLSearchCategories get _a => _native as a.GLSearchCategories;
  i.GLSearchCategories get _i => _native as i.GLSearchCategories;

  /// The categories at the top of the tree.
  List<GLSearchCategory> get top =>
      _android ? _categoriesA(_a.top) : _categoriesI(_i.topCategories());

  /// The categories with a name, in the languages of [localeSettings], whose words start with [words].
  List<GLSearchCategory> startedWith(
    List<String> words,
    GLMapLocaleSettings localeSettings,
  ) {
    if (!_android) {
      return _categoriesI(
        _i.categoriesStartedWith(
          words.toNSArray(),
          localeSettings: _iLocale(localeSettings),
        ),
      );
    }
    final locale = _aLocale(localeSettings);
    final array = _aStrings(words);
    final result = _a.getStartedWith(array, locale);
    array.release();
    return _categoriesA(result);
  }

  GLSearchCategory? findByName(String name) =>
      _find(name, (text) => _a.findByName(text), (text) => _i.findByName(text));

  /// The category with the stable [identifier], such as `cafe`.
  GLSearchCategory? findByIdentifier(String identifier) => _find(
    identifier,
    (text) => _a.findByIdentifier(text),
    (text) => _i.findByIdentifier(text),
  );

  GLSearchCategory? findByIconName(String iconName) => _find(
    iconName,
    (text) => _a.findByIconName(text),
    (text) => _i.findByIconName(text),
  );

  static GLSearchCategory? _find(
    String text,
    Object? Function(jni.JString) android,
    Object? Function(objc.NSString) ios,
  ) {
    final Object? native;
    if (_android) {
      final value = text.toJString();
      native = android(value);
      value.release();
    } else {
      native = ios(text.toNSString());
    }
    return native == null ? null : GLSearchCategory._(native);
  }
}
