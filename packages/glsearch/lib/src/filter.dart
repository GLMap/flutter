part of 'search.dart';

/// How the text of a [GLSearchFilter] has to match a value of an object.
enum GLSearchMatchType {
  /// A word of the value starts with the text.
  wordStart,

  /// A word of the value is the text.
  word,

  /// The whole value is the text.
  exact,
}

/// A group of tags a [GLSearchFilter] looks into.
enum GLSearchTagSet {
  /// Names in the languages of the search.
  name,

  /// Alternative names.
  altName,

  /// Street name and house number.
  address,

  /// Administrative region.
  region,
}

/// One condition of a [GLSearch]: a text in some tags of an object, or a category.
class GLSearchFilter extends _SearchNative {
  /// Objects with [query] in one of [tagSets]; the SDK's default tag sets when null.
  GLSearchFilter(String query, {Set<GLSearchTagSet>? tagSets})
    : _matchType = GLSearchMatchType.wordStart,
      super(_text(query, tagSets));

  /// Objects whose tag [tag] has the value [query].
  GLSearchFilter.withTag(String query, String tag)
    : _matchType = GLSearchMatchType.exact,
      super(_value(query, tag));

  /// Objects of [category].
  GLSearchFilter.withCategory(GLSearchCategory category)
    : _matchType = GLSearchMatchType.exact,
      super(_category(category));

  static Object _text(String query, Set<GLSearchTagSet>? tagSets) {
    _check();
    final mask = tagSets == null
        ? -1
        : tagSets.fold(0, (mask, tagSet) => mask | 1 << tagSet.index);
    if (!_android) {
      return i.GLSearchFlutterNative.filterWithQuery(
        query.toNSString(),
        tagSetMask: mask,
      );
    }
    final text = query.toJString();
    final filter = a.GLSearchNative.filterWithQuery(text, mask);
    text.release();
    return filter ?? (throw _invalid);
  }

  static Object _value(String query, String tag) {
    _check();
    if (!_android) {
      return i.GLSearchFlutterNative.filterWithValue(
        query.toNSString(),
        ofTag: tag.toNSString(),
      );
    }
    final text = query.toJString(), name = tag.toJString();
    // The Android SDK starts such a filter with a word start match, the iOS SDK with an exact one.
    final filter = a.GLSearchFilter.createWithQueryAndTag(text, name)
      ..matchType = GLSearchMatchType.exact.index;
    text.release();
    name.release();
    return filter;
  }

  static Object _category(GLSearchCategory category) {
    _check();
    return _android
        ? a.GLSearchFilter.createWithCategory(category._a) ?? (throw _invalid)
        : i.GLSearchFilter.alloc().initWithCategory(category._i);
  }

  static const _invalid = GLMapException(
    GLMapErrorKind.invalidArgument,
    'The search filter cannot be created',
  );

  a.GLSearchFilter get _a => _n as a.GLSearchFilter;
  i.GLSearchFilter get _i => _n as i.GLSearchFilter;
  GLSearchMatchType _matchType;

  /// Also looks into the tag [tag], such as `cuisine`.
  void addTag(String tag) {
    if (!_android) return _i.addTag(tag.toNSString());
    final filter = _a;
    final name = tag.toJString();
    filter.addTag(name);
    name.release();
  }

  void addTags(Iterable<String> tags) => tags.forEach(addTag);

  /// Also looks into the tag with the hash [tagHash]; see [GLSearch.matchedCategoryTags].
  void addTagHash(int tagHash) => _android
      ? _a.addTagHash(tagHash.toSigned(32))
      : _i.addTagHash(tagHash.toUnsigned(32));

  /// How the text has to match. Word start for a text filter, exact for a tag and for a category.
  GLSearchMatchType get matchType => _android
      ? _live(_matchType)
      : GLSearchMatchType.values[_i.matchType.value];
  set matchType(GLSearchMatchType value) {
    _android
        ? _a.matchType = value.index
        : _i.matchType = i.GLSearchMatchType.fromValue(value.index);
    _matchType = value;
  }
}
