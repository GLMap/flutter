part of 'search.dart';

/// What a [GLSearchRequest] asks for.
enum GLSearchRequestType {
  /// Places that match the whole text.
  search,

  /// Suggestions for a text that is still being typed.
  autocomplete,
}

/// A search by text and categories. The online search service and the offline maps
/// on the device answer it with the same ranking.
///
/// A result is a list of vector objects that carry what a list of places shows:
/// see [GLSearch.displayInfo].
class GLSearchRequest {
  GLSearchRequest(
    this.type,
    this.text, {
    this.center,
    this.limit = 0,
    this.locales,
    this.categories,
    this.visibleArea,
  });

  GLSearchRequestType type;

  /// The text the user typed. It may be empty when [categories] are given.
  String text;

  /// Places near this point rank higher; it is not a filter. Null ranks the whole world alike.
  GLMapGeoPoint? center;

  /// Maximum number of results; less than 1 means the default.
  int limit;

  /// Language codes by priority. Names are shown in the first one and matched in all of them;
  /// `native` stands for the local name. Null uses local names only.
  List<String>? locales;

  /// Identifiers of search categories, such as `cafe`; see [GLSearchCategory.identifier]. Null does not filter.
  List<String>? categories;

  /// The visible part of the map, a hint for the search around [center]; it is not a filter.
  GLMapBBox? visibleArea;

  final _running = <int>{};

  /// Asks the online search service. The caller disposes the result.
  ///
  /// Fails with a [GLMapException], of kind cancelled after [cancel].
  Future<GLMapVectorObjectList> startOnline() => _start(true);

  /// Searches the offline maps on the device. The caller disposes the result.
  ///
  /// Fails with a [GLMapException], of kind cancelled after [cancel].
  Future<GLMapVectorObjectList> startOffline() => _start(false);

  /// Cancels the searches this request has started and that have not ended.
  void cancel() {
    for (final id in _running.toList()) {
      _android ? a.GLSearchRequest.cancel(id) : i.GLSearchRequest.cancel(id);
    }
  }

  Future<GLMapVectorObjectList> _start(bool online) {
    _check();
    final result = Completer<GLMapVectorObjectList>();
    var id = 0;
    void complete(Object? objects, Object? error) {
      _running.remove(id);
      if (error != null) {
        result.completeError(GLMapCoreInterop.error(error));
      } else {
        result.complete(
          objects == null
              ? GLMapVectorObjectList()
              : GLMapCoreInterop.vectorObjectList(objects),
        );
      }
    }

    final center = this.center;
    final locales = this.locales;
    final categories = this.categories;
    final visibleArea = this.visibleArea;
    if (_android) {
      final callback = a.GLSearchNative$ResultsCallback.implement(
        a.$GLSearchNative$ResultsCallback(call: complete, call$async: true),
      );
      final query = text.toJString();
      final where = center == null
          ? null
          : (jni.JDoubleArray(2)
              ..[0] = center.lat
              ..[1] = center.lon);
      final names = locales == null ? null : _aStrings(locales);
      final kinds = categories == null ? null : _aStrings(categories);
      final area = visibleArea == null
          ? null
          : (jni.JDoubleArray(4)
              ..[0] = visibleArea.origin.x
              ..[1] = visibleArea.origin.y
              ..[2] = visibleArea.size.x
              ..[3] = visibleArea.size.y);
      id = a.GLSearchNative.startRequest(
        online,
        type.index,
        query,
        where,
        limit,
        names,
        kinds,
        area,
        callback,
      );
      for (final jni.JObject? object in [
        callback,
        query,
        where,
        names,
        kinds,
        area,
      ]) {
        object?.release();
      }
    } else {
      final request = i.GLSearchRequest.alloc().initWithType(
        i.GLSearchRequestType.fromValue(type.index),
        text: text.toNSString(),
      )..limit = limit;
      if (center != null) {
        request.center = ffi.Struct.create<i.GLMapGeoPoint>()
          ..lat = center.lat
          ..lon = center.lon;
      }
      if (locales != null) request.locales = locales.toNSArray();
      if (categories != null) request.categories = categories.toNSArray();
      if (visibleArea != null) request.visibleArea = _iBBox(visibleArea);
      final completion =
          i.ObjCBlock_ffiVoid_GLMapVectorObjectArray_NSError.listener(complete);
      id = online
          ? request.startOnlineWithCompletion(completion)
          : request.startOfflineWithCompletion(completion);
    }
    // The SDK returns 0 for a request it has answered without starting it.
    if (id != 0 && !result.isCompleted) _running.add(id);
    return result.future;
  }
}
