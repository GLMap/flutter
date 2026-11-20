part of 'route.dart';

/// The heights of the points of a route in metres: one height for each point of [GLRoute.points].
class GLRouteElevation extends _RouteNative {
  GLRouteElevation._(super.native);

  a.GLRouteElevation get _a => _n as a.GLRouteElevation;
  i.GLRouteElevation get _i => _n as i.GLRouteElevation;

  /// Asks the online service for the heights of [route] and stores them in the route. The caller disposes the result.
  ///
  /// A route that has its heights answers with them at once.
  /// Fails with a [GLMapException]: of kind cancelled after [cancelRequest], of kind disposed when the route is disposed.
  static Future<GLRouteElevation> requestHeightForRoute(GLRoute route) =>
      _request(route, false, false);

  /// Reads the heights of [route] from the downloaded elevation data and stores them in the route. The caller disposes the result.
  ///
  /// Without [allowPartial] it fails when the data of a part of the route is missing.
  static Future<GLRouteElevation> requestOfflineHeightForRoute(
    GLRoute route, {
    bool allowPartial = false,
  }) => _request(route, true, allowPartial);

  /// Cancels the height requests of [route] that have not ended.
  static void cancelRequest(GLRoute route) {
    route._n;
    _stop(route, GLMapErrorKind.cancelled, 'The height request was cancelled');
  }

  /// The lowest height.
  double get min => _android ? _a.min : _i.min;

  /// The highest height.
  double get max => _android ? _a.max : _i.max;

  /// The height of a point of the route; NaN for an index outside the route.
  double heightAtIndex(int index) => index < 0
      ? double.nan
      : _android
      ? _a.getHeightAtIndex(index)
      : i.GLRouteFlutterNative.heightAtIndex(index, ofElevation: _i);

  static Future<GLRouteElevation> _request(
    GLRoute route,
    bool offline,
    bool allowPartial,
  ) {
    final native = route._n;
    // A route answers with the heights it has: the Android SDK starts nothing for such a route.
    final known = route.heightData;
    if (known != null) return Future.value(known);
    final result = Completer<GLRouteElevation>();
    void complete(Object? elevation, Object? error) {
      route._heights.remove(result);
      if (result.isCompleted) {
        _drop(elevation, error);
      } else if (elevation != null) {
        result.complete(GLRouteElevation._(elevation));
      } else {
        result.completeError(
          error == null
              ? const GLMapException(GLMapErrorKind.system, 'No heights')
              : GLMapCoreInterop.error(error),
        );
      }
    }

    final int id;
    if (_android) {
      final callback = a.GLRouteNative$ElevationCallback.implement(
        a.$GLRouteNative$ElevationCallback(call: complete, call$async: true),
      );
      id = a.GLRouteNative.requestHeight(
        native as a.GLRoute,
        offline,
        allowPartial,
        callback,
      );
      callback.release();
    } else {
      final completion = i.ObjCBlock_ffiVoid_GLRouteElevation_NSError.listener(
        complete,
      );
      id = offline
          ? i.GLRouteElevation.requestOfflineHeightForRoute(
              native as i.GLRoute,
              allowPartial: allowPartial,
              completionBlock: completion,
            )
          : i.GLRouteElevation.requestHeightForRoute(
              native as i.GLRoute,
              completionBlock: completion,
            );
    }
    if (id == 0) {
      // Nothing has started and no answer follows.
      return Future.error(
        const GLMapException(_invalid, 'The route has no points'),
      );
    }
    route._heights[result] = id;
    return result.future;
  }

  static void _stop(GLRoute route, GLMapErrorKind kind, String message) {
    final stopped = Map.of(route._heights);
    route._heights.clear();
    for (final MapEntry(key: result, value: id) in stopped.entries) {
      _android
          ? a.GLRouteElevation.cancelRequest(id)
          : i.GLRouteElevation.cancelRequest(id);
      result.completeError(GLMapException(kind, message));
    }
  }
}
