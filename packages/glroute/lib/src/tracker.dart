part of 'route.dart';

/// Follows a traveller along a route: the maneuver ahead, what is left of the route and whether the traveller is on it.
///
/// Dispose a tracker before its routes.
class GLRouteTracker extends _RouteNative {
  /// Tracks one route.
  GLRouteTracker(GLRoute route) : this.withRoutes([route]);

  /// Tracks several routes, such as a route with its [GLRoute.alternates]; a traveller
  /// who leaves the current route for another one of [routes] is followed on that one.
  GLRouteTracker.withRoutes(List<GLRoute> routes, {int currentRoute = 0})
    : _routes = List.unmodifiable(routes),
      super(_create(routes, currentRoute));

  static Object _create(List<GLRoute> routes, int currentRoute) {
    if (routes.isEmpty || routes.length > 127) {
      throw const GLMapException(_invalid, 'A tracker needs 1 to 127 routes');
    }
    RangeError.checkValidIndex(currentRoute, routes, 'currentRoute');
    final Object? native;
    if (_android) {
      final array = jni.JArray.of(a.GLRoute.type, [
        for (final route in routes) route._a,
      ]);
      native = a.GLRouteNative.createTracker(array, currentRoute);
      array.release();
    } else {
      final array = objc.NSMutableArray();
      for (final route in routes) {
        array.addObject(route._i);
      }
      native = i.GLRouteTracker.alloc().initWithRoutes(
        array,
        currentRoute: currentRoute,
      );
    }
    return native ??
        (throw const GLMapException(_invalid, 'The routes cannot be tracked'));
  }

  final List<GLRoute> _routes;
  GLRouteManeuver? _maneuver;

  a.GLRouteTracker get _a => _n as a.GLRouteTracker;
  i.GLRouteTracker get _i => _n as i.GLRouteTracker;

  /// Takes the location of the traveller and returns the maneuver ahead, or null when the route has none.
  ///
  /// [userBearing] is the direction of travel in degrees clockwise from north; NaN when unknown.
  /// The other members describe the last location given here.
  GLRouteManeuver? updateLocation(
    GLMapGeoPoint location, {
    double userBearing = double.nan,
  }) {
    final int index;
    if (_android) {
      final maneuver = _a.updateLocation(
        location.lat,
        location.lon,
        userBearing,
      );
      if (maneuver == null) return _maneuver = null;
      index = maneuver.index;
      // The Android tracker keeps the object, so only the reference goes.
      maneuver.release();
    } else {
      final maneuver = _i.updateLocation(
        _iGeo(location),
        userBearing: userBearing,
      );
      if (maneuver == null) return _maneuver = null;
      index = maneuver.index;
    }
    return _maneuver = _routes[currentRoute].maneuvers[index];
  }

  /// Whether the traveller is on the current route.
  bool get onRoute => _android ? _a.isOnRoute : _i.onRoute;

  /// The route the traveller is followed on, as an index of the routes of the tracker.
  int get currentRoute => _android ? _a.currentRoute : _i.currentRoute;
  set currentRoute(int value) {
    RangeError.checkValidIndex(value, _routes, 'currentRoute');
    _android ? _a.currentRoute = value : _i.currentRoute = value;
    _maneuver = null;
  }

  /// The place of the traveller on the route.
  GLMapPoint get locationOnRoute =>
      _android ? _pointA(_a.locationOnRoute) : _pointI(_i.locationOnRoute);

  /// How far the traveller is along the line of the route, as a fractional index of its points: a `GLMapTrack.progressIndex`.
  double get progressIndex => _android ? _a.progressIndex : _i.progressIndex;

  /// Distance from the traveller to the route in metres.
  double get distanceFromRoute =>
      _android ? _a.distanceFromRoute : _i.distanceFromRoute;

  /// The direction of the route at the traveller in degrees clockwise from north.
  double get bearingAngleOnRoute =>
      _android ? _a.bearingAngleOnRoute : _i.bearingAngleOnRoute;

  /// Distance to the maneuver ahead in metres.
  double get distanceToNextManeuver =>
      _android ? _a.distanceToNextManeuver : _i.distanceToNextManeuver;

  /// Straight distance to the last point of the route in metres.
  double get distanceToLastPoint =>
      _android ? _a.distanceToLastPoint : _i.distanceToLastPoint;

  /// Distance along the route to its end in metres.
  double get remainingDistance =>
      _android ? _a.remainingDistance : _i.remainingDistance;

  /// Estimated time to the end of the route in seconds.
  double get remainingDuration =>
      _android ? _a.remainingDuration : _i.remainingDuration;

  /// The point of [GLRoute.targetPoint] the traveller goes to next; -1 when the route has none.
  int get currentTargetPointIndex {
    final index = _android
        ? _a.currentTargetPointIndex
        : _i.currentTargetPointIndex;
    return index >= 0xFFFFFFFF ? -1 : index;
  }

  set currentTargetPointIndex(int value) {
    RangeError.checkNotNegative(value, 'currentTargetPointIndex');
    _android
        ? _a.currentTargetPointIndex = value
        : _i.currentTargetPointIndex = value;
  }

  /// The first short instruction from the maneuver ahead to the end of the route.
  String? get nextShortInstruction {
    if (!_android) return _text(_i.nextShortInstruction?.toDartString());
    final tracker = _a;
    final maneuver = _maneuver;
    if (maneuver == null) return null;
    return _textA(
      _routes[tracker.currentRoute]._a.getNextShortInstruction(maneuver._a),
    );
  }

  /// Whether the traveller has passed a point that lies within [maxDistance] metres of the route.
  bool didPassPoint(GLMapGeoPoint point, double maxDistance) => _android
      ? a.GLRouteNative.didPassPoint(_a, point.lat, point.lon, maxDistance)
      : _i.didPassPoint(_iGeo(point), maxDistance: maxDistance);

  /// Whether the traveller has passed the place where a route leaves the current one.
  bool didPassRoute(int routeIndex) {
    RangeError.checkValidIndex(routeIndex, _routes, 'routeIndex');
    return _android ? _a.didPassRoute(routeIndex) : _i.didPassRoute(routeIndex);
  }

  /// The box around the next [length] metres of the route from the traveller.
  GLMapBBox bboxForSegment(double length) => _android
      ? _bboxA(a.GLRouteNative.bboxForSegment(_a, length)!)
      : _bboxI(_i.bboxForSegment(length));
}
