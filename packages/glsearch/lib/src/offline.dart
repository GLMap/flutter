part of 'search.dart';

/// How much of an address [GLSearch.address] writes.
enum GLSearchAddressStyle {
  /// Street and house number.
  local,

  /// City and country.
  region,

  /// Street, house number, city and country.
  streetRegion,

  /// Everything known.
  all,
}

/// How a search result is shown on the map.
enum GLSearchGeometryKind {
  point,
  line,

  /// A polygon, or the label point of one; see [GLSearch.visiblePolygonFragments].
  polygon,

  /// A relation such as a route: its point is an anchor, its bbox spans the members.
  relation,
}

/// What a list of places shows for a search result.
@immutable
class GLSearchDisplayInfo {
  const GLSearchDisplayInfo(
    this.title,
    this.secondaryText,
    this.types,
    this.category,
  );

  /// The first line.
  final GLMapValue? title;

  /// A short address for the second line.
  final GLMapValue? secondaryText;

  /// Kinds of the result, such as `poi` and `cafe`.
  final List<String> types;

  /// The category, which names the icon.
  final GLSearchCategory? category;
}

/// A search in the offline maps on the device: the objects that pass every filter, best first.
///
/// The static members answer questions about one object or one place of a map.
class GLSearch extends _SearchNative {
  /// A search without filters; it names and ranks results in the languages of the system until [setLocaleSettings].
  GLSearch() : super(_create());

  GLSearch._(super.native);

  static Object _create() {
    _check();
    return _android ? a.GLSearch() : i.GLSearch.alloc().init();
  }

  /// A search with the settings and filters of [toJSON], or null for invalid JSON.
  static GLSearch? fromJSON(String json) {
    _check();
    final Object? native;
    if (_android) {
      final text = json.toJString();
      native = a.GLSearch.ParseFromJSON(text);
      text.release();
    } else {
      native = i.GLSearch.alloc().initFromJSON(json.toNSString());
    }
    return native == null ? null : GLSearch._(native);
  }

  /// The settings and filters, for [fromJSON].
  String toJSON() => _android
      ? _a.toJSON().toDartString(releaseOriginal: true)
      : _i.toJSON().toDartString();

  a.GLSearch get _a => _n as a.GLSearch;
  i.GLSearch get _i => _n as i.GLSearch;

  final _pending = <Completer<GLMapVectorObjectList>>{};

  static const _anyType = {
    GLMapVectorObjectType.point,
    GLMapVectorObjectType.line,
    GLMapVectorObjectType.polygon,
    GLMapVectorObjectType.relation,
  };

  /// Sets the languages to search in; results named in the first ones come first.
  void setLocaleSettings(GLMapLocaleSettings localeSettings) => _android
      ? _a.localeSettings = _aLocale(localeSettings)
      : _i.setLocaleSettings(_iLocale(localeSettings));

  /// Limits the search to vector tiles, given by their ids; a tile inside another given one is skipped.
  void setTiles(Iterable<int> tiles) {
    if (_android) {
      final search = _a;
      final ids = tiles.toList();
      final array = jni.JLongArray(ids.length)..setRange(0, ids.length, ids);
      search.tiles = array;
      array.release();
    } else {
      final ids = objc.NSMutableSet();
      for (final tile in tiles) {
        ids.addObject(tile.toNSNumber());
      }
      _i.setTiles(ids);
    }
  }

  /// Adds a filter; a result passes every filter. Later changes of [filter] do not reach this search.
  void addFilter(GLSearchFilter filter) =>
      _android ? _a.addFilter(filter._a) : _i.addFilter(filter._i);

  /// Maximum number of results.
  int get limit => _android ? _a.limit : _i.limit;
  set limit(int value) => _android ? _a.limit = value : _i.limit = value;

  /// Results nearer to this point rank higher: usually the location of the user or the center of the map.
  GLMapPoint get center => _android ? _pointA(_a.center) : _pointI(_i.center);
  set center(GLMapPoint value) {
    if (!_android) {
      _i.center = _iPoint(value);
      return;
    }
    final point = _aPoint(value);
    _a.center = point;
    point.release();
  }

  /// The area to search in.
  GLMapBBox get bbox => _android ? _bboxA(_a.bBox) : _bboxI(_i.bbox);
  set bbox(GLMapBBox value) {
    if (!_android) {
      _i.bbox = _iBBox(value);
      return;
    }
    final box = _aBBox(value);
    _a.bBox = box;
    box.release();
  }

  /// Whether the search also loads the areas that hold a result, which makes [address] of the results faster.
  bool get needEnclosingAreas =>
      _android ? _a.needEnclosingAreas : _i.needEnclosingAreas;
  set needEnclosingAreas(bool value) =>
      _android ? _a.needEnclosingAreas = value : _i.needEnclosingAreas = value;

  /// The geometry types to search for; all of them by default.
  Set<GLMapVectorObjectType> get objectTypes {
    final mask = _android ? _a.objectTypes : _i.objectTypes;
    return {
      for (final type in _anyType)
        if (mask & type.value != 0) type,
    };
  }

  set objectTypes(Set<GLMapVectorObjectType> value) {
    final mask = value.fold(0, (mask, type) => mask | type.value);
    _android ? _a.objectTypes = mask : _i.objectTypes = mask;
  }

  /// Searches on the calling thread, which keeps the user interface waiting; see [searchAsync]. The caller disposes the result.
  GLMapVectorObjectList search() =>
      GLMapCoreInterop.vectorObjectList(_android ? _a.search() : _i.search());

  /// Searches on a background thread. The caller disposes the result.
  ///
  /// Fails with a [GLMapException] of kind cancelled after [cancel] and of kind disposed after [dispose].
  Future<GLMapVectorObjectList> searchAsync() {
    final native = _n;
    final result = Completer<GLMapVectorObjectList>();
    void complete(Object? objects) {
      _pending.remove(result);
      if (result.isCompleted) {
        // A search that was cancelled still reports, with nothing found.
        if (objects != null) GLMapCoreInterop.release(objects);
      } else {
        result.complete(
          objects == null
              ? GLMapVectorObjectList()
              : GLMapCoreInterop.vectorObjectList(objects),
        );
      }
    }

    if (_android) {
      final callback = a.GLSearchNative$ResultsCallback.implement(
        a.$GLSearchNative$ResultsCallback(
          call: (objects, error) => complete(objects),
          call$async: true,
        ),
      );
      a.GLSearchNative.searchAsync(native as a.GLSearch, callback);
      callback.release();
    } else {
      (native as i.GLSearch).searchAsyncWithCompletionBlock(
        i.ObjCBlock_ffiVoid_GLMapVectorObjectArray.listener(complete),
      );
    }
    _pending.add(result);
    return result.future;
  }

  /// Cancels the running [searchAsync] calls.
  void cancel() {
    _android ? _a.cancel() : _i.cancel();
    _fail(GLMapErrorKind.cancelled, 'The search was cancelled');
  }

  /// Releases the search; running [searchAsync] calls are cancelled.
  @override
  void dispose() {
    if (isDisposed) return;
    if (_pending.isNotEmpty) _android ? _a.cancel() : _i.cancel();
    super.dispose();
    _fail(GLMapErrorKind.disposed, 'GLSearch has been disposed');
  }

  void _fail(GLMapErrorKind kind, String message) {
    for (final result in _pending.toList()) {
      if (!result.isCompleted) {
        result.completeError(GLMapException(kind, message));
      }
    }
  }

  // Questions about one object or one place.

  /// Splits a text into words the way the search index does.
  static List<String> splitByWords(String string) {
    _check();
    if (_android) {
      final text = string.toJString();
      final words = a.GLSearch.SplitByWords(text);
      text.release();
      return _stringsA(words);
    }
    final words = i.GLSearch.splitByWords(string.toNSString());
    return [
      for (var n = 0; n < words.count; n++)
        objc.NSString.as(words.objectAtIndex(n)).toDartString(),
    ];
  }

  /// The object of the offline maps nearest to [point] within [maxDistance] metres, or null.
  ///
  /// With [filters], the nearest one that has the tag value of one of them.
  static GLMapVectorObject? nearest(
    GLMapGeoPoint point,
    double maxDistance, {
    List<GLSearchFilter>? filters,
  }) {
    _check();
    if (_android) {
      final array = _aFilters(filters);
      final result = a.GLSearchNative.nearest(
        point.lat,
        point.lon,
        maxDistance,
        array,
      );
      array?.release();
      return _object(result);
    }
    return _object(
      i.GLSearch.nearestToPoint(
        _iPoint(GLMapPoint.fromGeoPoint(point)),
        maxDistance: maxDistance,
        withFilters: _iFilters(filters),
      ),
    );
  }

  /// The relation with the OpenStreetMap id [osmID] in the offline maps at [point], or null.
  ///
  /// The `osm_id` tag of a relation is that id with a minus sign.
  static GLMapVectorObject? findRelationNearPoint(GLMapPoint point, int osmID) {
    _check();
    return _object(
      _android
          ? a.GLSearchNative.findRelationNearPoint(point.x, point.y, osmID)
          : i.GLSearch.findRelationNearPoint(_iPoint(point), osmID: osmID),
    );
  }

  /// The object of the offline maps whose label [state] shows within [maxDistance] logical pixels of [point] of the view, or null.
  static GLMapVectorObject? mapObjectNearPoint(
    GLMapViewState state,
    Offset point,
    double maxDistance,
  ) {
    _check();
    final native = GLMapCoreInterop.handle(state);
    if (_android) {
      final scale = GLMapCoreInterop.screenScale;
      return _object(
        a.GLSearch.MapObjectNearPoint(
          native as a.GLMapViewState,
          point.dx * scale,
          point.dy * scale,
          maxDistance,
        ),
      );
    }
    return _object(
      i.GLSearchFlutterNative.mapObjectNearPoint(
        ffi.Struct.create<objc.CGPoint>()
          ..x = point.dx
          ..y = point.dy,
        inState: native as i.GLMapViewState,
        maxDistance: maxDistance,
      ),
    );
  }

  /// The relations, such as transit routes, that [state] shows within [maxDistance] logical pixels of the map point [point].
  ///
  /// With [filters], the ones that have the tag value of one of them.
  static List<GLMapVectorObject> relationsNearPoint(
    GLMapViewState state,
    GLMapPoint point,
    double maxDistance, {
    List<GLSearchFilter>? filters,
  }) {
    _check();
    final native = GLMapCoreInterop.handle(state);
    if (_android) {
      final array = _aFilters(filters);
      final result = a.GLSearchNative.relationsNearPoint(
        native as a.GLMapViewState,
        point.x,
        point.y,
        maxDistance,
        array,
      );
      array?.release();
      return _objectsA(result);
    }
    return _objectsI(
      i.GLSearchFlutterNative.relationsNearPoint(
        _iPoint(point),
        inState: native as i.GLMapViewState,
        maxDistance: maxDistance,
        filters: _iFilters(filters),
      ),
    );
  }

  /// The parts of a polygon result that the map of [state] draws: a fill polygon, then outline lines.
  ///
  /// Null when nothing of it is visible. Tiles arrive one by one: ask again when the visible tiles change.
  static GLMapVectorObjectList? visiblePolygonFragments(
    GLMapViewState state,
    GLMapVectorObject object,
  ) {
    _check();
    final native = GLMapCoreInterop.handle(state);
    return _objects(
      _android
          ? a.GLSearch.VisiblePolygonFragments(
              native as a.GLMapViewState,
              _aObject(object),
            )
          : i.GLSearchFlutterNative.visiblePolygonFragmentsOf(
              _iObject(object),
              inState: native as i.GLMapViewState,
            ),
    );
  }

  /// The category a search has found for [object], or null.
  static GLSearchCategory? searchCategory(GLMapVectorObject object) {
    _check();
    final Object? native = _android
        ? a.GLSearch.GetSearchCategory(_aObject(object))
        : i.GLSearchFlutterNative.searchCategoryOf(_iObject(object));
    return native == null ? null : GLSearchCategory._(native);
  }

  /// Finds the categories of [objects] from their tags, for [searchCategory].
  static void fillSearchCategory(GLMapVectorObjectList objects) {
    _check();
    final native = GLMapCoreInterop.handle(objects);
    _android
        ? a.GLSearch.FillSearchCategory(native as a.GLMapVectorObjectList)
        : i.GLSearchCategories.getSharedCategories().fillCategories(
            native as i.GLMapVectorObjectArray,
          );
  }

  static GLSearchGeometryKind geometryKind(GLMapVectorObject object) {
    _check();
    return GLSearchGeometryKind.values[_android
        ? a.GLSearch.GetGeometryKind(_aObject(object))
        : i.GLSearchFlutterNative.geometryKindOf(_iObject(object))];
  }

  /// What a list of places shows for a result of a [GLSearchRequest], in the languages of [localeSettings].
  ///
  /// For other objects Android derives the same data, iOS has the title and the category only.
  static GLSearchDisplayInfo displayInfo(
    GLMapVectorObject object,
    GLMapLocaleSettings localeSettings,
  ) {
    _check();
    if (_android) {
      final info = a.GLSearch.GetDisplayInfo(
        _aObject(object),
        _aLocale(localeSettings),
      );
      if (info == null) return const GLSearchDisplayInfo(null, null, [], null);
      final category = info.category;
      final result = GLSearchDisplayInfo(
        GLMapCoreInterop.value(info.title),
        GLMapCoreInterop.value(info.secondaryText),
        _stringsA(info.types),
        category == null ? null : GLSearchCategory._(category),
      );
      info.release();
      return result;
    }
    final native = _iObject(object);
    final category = i.GLSearchFlutterNative.searchCategoryOf(native);
    return GLSearchDisplayInfo(
      object.localizedName(localeSettings),
      GLMapCoreInterop.value(
        i.GLSearchFlutterNative.searchSecondaryTextOf(native),
      ),
      [
        for (final type in _valuesI(
          i.GLSearchFlutterNative.searchTypesOf(native),
        ))
          ?type.asString(),
      ],
      category == null ? null : GLSearchCategory._(category),
    );
  }

  /// The tags that put [object] into its category, by tag hash; empty when it has no category.
  static Map<int, GLMapValue> matchedCategoryTags(GLMapVectorObject object) {
    _check();
    if (_android) {
      final tags = a.GLSearchNative.matchedCategoryTags(_aObject(object));
      if (tags == null) return {};
      final hashes = tags.hashes!, values = tags.values!;
      final result = {
        for (var n = 0; n < hashes.length; n++)
          hashes[n].toUnsigned(32): ?GLMapCoreInterop.value(values[n]),
      };
      for (final jni.JObject local in [hashes, values, tags]) {
        local.release();
      }
      return result;
    }
    final tags = i.GLSearchFlutterNative.matchedCategoryTagsOf(
      _iObject(object),
    );
    if (tags == null) return {};
    final keys = tags.allKeys;
    return {
      for (var n = 0; n < keys.count; n++)
        objc.NSNumber.as(keys.objectAtIndex(n))
            .unsignedIntValue: ?GLMapCoreInterop.value(
          tags.objectForKey(keys.objectAtIndex(n)),
        ),
    };
  }

  /// The address of [object] in the languages of [localeSettings], or null when the maps have none.
  static GLMapValue? address(
    GLMapVectorObject object,
    GLSearchAddressStyle style,
    GLMapLocaleSettings localeSettings,
  ) {
    _check();
    return GLMapCoreInterop.value(
      _android
          ? a.GLSearch.GetAddress(
              _aObject(object),
              style.index,
              _aLocale(localeSettings),
            )
          : i.GLSearchFlutterNative.addressOf(
              _iObject(object),
              style: i.GLSearchAddressStyle.fromValue(style.index),
              localeSettings: _iLocale(localeSettings),
            ),
    );
  }

  /// The names of the places that hold [object], such as its city and its country, in the languages of [localeSettings].
  static List<GLMapValue> localizedAddressNames(
    GLMapVectorObject object,
    GLMapLocaleSettings localeSettings,
  ) {
    _check();
    return _android
        ? _valuesA(
            a.GLSearch.LocalizedAddressNames(
              _aObject(object),
              _aLocale(localeSettings),
            ),
          )
        : _valuesI(
            i.GLSearchFlutterNative.localizedAddressNamesOf(
              _iObject(object),
              localeSettings: _iLocale(localeSettings),
            ),
          );
  }

  /// The line members of [relation] glued into lines in travel direction, forward or backward; null when the maps have none.
  ///
  /// Reads [map], or any offline map that has the relation.
  static GLMapVectorObject? loadMergedRelationLines(
    GLMapVectorObject relation,
    bool isForward, {
    GLMapInfo? map,
  }) {
    _checkRelation(relation);
    final info = map == null ? null : GLMapCoreInterop.handle(map);
    return _object(
      _android
          ? a.GLSearch.LoadMergedRelationLines(
              _aObject(relation) as a.GLMapVectorRelation,
              isForward,
              info as a.GLMapInfo?,
            )
          : i.GLSearchFlutterNative.loadMergedLinesOf(
              _iObject(relation),
              forward: isForward,
              inMap: info as i.GLMapInfo?,
            ),
    );
  }

  /// The stops and platforms of a route [relation] in route order, each with a `role` tag; null when the maps have none.
  ///
  /// Reads [map], or every offline map.
  static GLMapVectorObjectList? loadRelationStops(
    GLMapVectorObject relation, {
    GLMapInfo? map,
  }) {
    _checkRelation(relation);
    final info = map == null ? null : GLMapCoreInterop.handle(map);
    return _objects(
      _android
          ? a.GLSearch.LoadRelationStops(
              _aObject(relation) as a.GLMapVectorRelation,
              info as a.GLMapInfo?,
            )
          : i.GLSearchFlutterNative.loadStopsOf(
              _iObject(relation),
              inMap: info as i.GLMapInfo?,
            ),
    );
  }

  static void _checkRelation(GLMapVectorObject object) {
    _check();
    if (object.type != GLMapVectorObjectType.relation) {
      throw const GLMapException(
        GLMapErrorKind.invalidArgument,
        'The object is not a relation',
      );
    }
  }
}
