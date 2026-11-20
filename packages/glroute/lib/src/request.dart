part of 'route.dart';

/// A request for a route through points. The online routing service answers it, or the
/// routing engine on the device from downloaded navigation data.
///
/// A new request is in the [GLRouteMode.auto] mode and asks for instructions in the language of the system.
class GLRouteRequest extends _RouteNative {
  GLRouteRequest() : super(_create());

  static Object _create() {
    _check();
    return _android
        ? a.GLRouteNative.createRequest()!
        : i.GLRouteRequest.alloc().init();
  }

  a.GLRouteRequest get _a => _n as a.GLRouteRequest;
  i.GLRouteRequest get _i => _n as i.GLRouteRequest;

  /// The requests that have not ended, with the native id of each; 0 has no task to cancel.
  final _pending = <Completer<GLRoute>, int>{};

  /// Adds a point of the route; a route needs two of them or more.
  void addPoint(GLRoutePoint point) => _android
      ? a.GLRouteNative.addPoint(
          _a,
          point.point.lat,
          point.point.lon,
          point.heading,
          point.type.index,
        )
      : _i.addPoint(_iRoutePoint(point));

  /// Adds a place the route has to avoid.
  void addExcludeLocation(GLRoutePoint point) => _android
      ? a.GLRouteNative.addExcludeLocation(
          _a,
          point.point.lat,
          point.point.lon,
          point.heading,
          point.type.index,
        )
      : _i.addExcludeLocation(_iRoutePoint(point));

  /// Adds an area, given by its outer ring, whose roads the route has to avoid.
  ///
  /// To avoid a few roads [addExcludeLocation] is much faster.
  void addExcludePolygon(List<GLMapGeoPoint> points) {
    if (_android) {
      final request = _a;
      final latLon = jni.JDoubleArray(points.length * 2);
      for (var n = 0; n < points.length; n++) {
        latLon[n * 2] = points[n].lat;
        latLon[n * 2 + 1] = points[n].lon;
      }
      a.GLRouteNative.addExcludePolygon(request, latLon);
      latLon.release();
      return;
    }
    final request = _i;
    final ring = calloc<i.GLMapGeoPoint>(points.length);
    try {
      for (var n = 0; n < points.length; n++) {
        (ring + n).ref
          ..lat = points[n].lat
          ..lon = points[n].lon;
      }
      request.addExcludePolygon(ring, count: points.length);
    } finally {
      calloc.free(ring);
    }
  }

  /// Names the request; the routing service sends the name back with its answer.
  void setRequestID(String requestID) {
    if (_android) {
      final text = requestID.toJString();
      _a.requestID = text;
      text.release();
    } else {
      _i.setRequestID(requestID.toNSString());
    }
  }

  /// Sets the travel mode with the default costing options of the routing engine.
  void setModeWithDefaultOptions(GLRouteMode mode) => _android
      ? a.GLRouteNative.setModeWithDefaultOptions(_a, mode.index)
      : _i.setModeWithDefaultOptions(i.GLRouteMode.fromValue(mode.index));

  /// Sets the [GLRouteMode.auto] mode. Later changes of [options] do not reach the request.
  void setAutoWithOptions(CostingOptionsAuto options) => _android
      ? _setA(options._toA(), (to) => _a.autoWithOptions = to)
      : _i.setAutoWithOptions(options._toI());

  /// Sets the [GLRouteMode.bicycle] mode.
  void setBicycleWithOptions(CostingOptionsBicycle options) => _android
      ? _setA(options._toA(), (to) => _a.bicycleWithOptions = to)
      : _i.setBicycleWithOptions(options._toI());

  /// Sets the [GLRouteMode.pedestrian] mode.
  void setPedestrianWithOptions(CostingOptionsPedestrian options) => _android
      ? _setA(options._toA(), (to) => _a.pedestrianWithOptions = to)
      : _i.setPedestrianWithOptions(options._toI());

  /// Sets the [GLRouteMode.straight] mode.
  void setStraightWithOptions(CostingOptionsStraight options) => _android
      ? _setA(a.CostingOptions$Straight(), (to) => _a.straightWithOptions = to)
      : _i.setModeWithDefaultOptions(i.GLRouteMode.GLRouteMode_Straight);

  /// Sets the [GLRouteMode.bus] mode.
  void setBusWithOptions(CostingOptionsAuto options) => _android
      ? _setA(options._toA(), (to) => _a.busWithOptions = to)
      : _i.setBusWithOptions(options._toI());

  /// Sets the [GLRouteMode.bikeshare] mode.
  void setBikeshareWithOptions(CostingOptionsBicycle options) => _android
      ? _setA(options._toA(), (to) => _a.bikeshareWithOptions = to)
      : _i.setBikeshareWithOptions(options._toI());

  /// Sets the [GLRouteMode.truck] mode.
  void setTruckWithOptions(CostingOptionsTruck options) => _android
      ? _setA(options._toA(), (to) => _a.truckWithOptions = to)
      : _i.setTruckWithOptions(options._toI());

  /// Sets the [GLRouteMode.taxi] mode.
  void setTaxiWithOptions(CostingOptionsAuto options) => _android
      ? _setA(options._toA(), (to) => _a.taxiWithOptions = to)
      : _i.setTaxiWithOptions(options._toI());

  /// Sets the [GLRouteMode.motorScooter] mode.
  void setMotorScooterWithOptions(CostingOptionsMotorScooter options) =>
      _android
      ? _setA(options._toA(), (to) => _a.motorScooterWithOptions = to)
      : _i.setMotorScooterWithOptions(options._toI());

  /// Sets the [GLRouteMode.motorcycle] mode.
  void setMotorcycleWithOptions(CostingOptionsMotorcycle options) => _android
      ? _setA(options._toA(), (to) => _a.motorcycleWithOptions = to)
      : _i.setMotorcycleWithOptions(options._toI());

  static void _setA<T extends jni.JObject>(T options, void Function(T) set) {
    try {
      set(options);
    } finally {
      options.release();
    }
  }

  GLRouteMode get mode =>
      GLRouteMode.values[_android ? _a.mode : _i.mode.value];

  /// Whether the routing engine may reorder the points between the first and the last one for a faster route.
  bool get optimize => _android ? _a.optimize : _i.optimize;
  set optimize(bool value) =>
      _android ? _a.optimize = value : _i.optimize = value;

  /// How many other routes to ask for; there may be fewer, and none for more than two points. Default 2.
  int get alternates => _android ? _a.alternates : _i.alternates;
  set alternates(int value) =>
      _android ? _a.alternates = value : _i.alternates = value;

  /// The language of the instructions, such as `en` or `de`.
  String get locale => _android
      ? _a.locale?.toDartString(releaseOriginal: true) ?? ''
      : i.GLRouteFlutterNative.localeOfRequest(_i).toDartString();
  set locale(String value) {
    if (_android) {
      final text = value.toJString();
      _a.locale = text;
      text.release();
    } else {
      _i.locale = value.toNSString();
    }
  }

  /// The units of the distances in the instructions.
  GLUnitSystem get unitSystem =>
      GLUnitSystem.values[_android ? _a.unitSystem : _i.unitSystem.value];
  set unitSystem(GLUnitSystem value) => _android
      ? _a.unitSystem = value.index
      : _i.unitSystem = i.GLUnitSystem.fromValue(value.index);

  /// The request as the routing engine receives it; empty before the first point.
  String get json => _android
      ? _a.json?.toDartString(releaseOriginal: true) ?? ''
      : i.GLRouteFlutterNative.jsonOfRequest(_i).toDartString();

  /// Asks the online routing service. The caller disposes the route.
  ///
  /// Fails with a [GLMapException]: of kind cancelled after [cancel], of kind disposed after [dispose].
  Future<GLRoute> startOnline() => _start(null);

  /// Builds the route on the device from the downloaded navigation data. The caller disposes the route.
  ///
  /// [config] is the configuration of the Valhalla routing engine, a JSON text.
  /// Fails with a [GLMapException]: of kind valhalla without navigation data for the points,
  /// of kind cancelled after [cancel], of kind disposed after [dispose].
  Future<GLRoute> startOffline(String config) => _start(config);

  /// Cancels the requests this object has started and that have not ended.
  void cancel() {
    _n;
    _stop(GLMapErrorKind.cancelled, 'The route request was cancelled');
  }

  /// Releases the request; what it has started and has not ended is cancelled.
  @override
  void dispose() {
    if (isDisposed) return;
    _stop(GLMapErrorKind.disposed, 'GLRouteRequest has been disposed');
    super.dispose();
  }

  Future<GLRoute> _start(String? config) {
    final native = _n;
    final result = Completer<GLRoute>();
    void complete(Object? route, Object? error) {
      _pending.remove(result);
      if (result.isCompleted) {
        _drop(route, error);
      } else if (route != null) {
        result.complete(GLRoute._(route));
      } else {
        result.completeError(
          error == null
              ? const GLMapException(GLMapErrorKind.system, 'No route')
              : GLMapCoreInterop.error(error),
        );
      }
    }

    final int id;
    if (_android) {
      final callback = a.GLRouteNative$RouteCallback.implement(
        a.$GLRouteNative$RouteCallback(call: complete, call$async: true),
      );
      final text = config?.toJString();
      id = a.GLRouteNative.start(native as a.GLRouteRequest, text, callback);
      text?.release();
      callback.release();
    } else {
      final request = native as i.GLRouteRequest;
      final completion = i.ObjCBlock_ffiVoid_GLRoute_NSError.listener(complete);
      id = config == null
          ? request.startOnlineWithCompletion(completion)
          : request.startOfflineWithConfig(
              config.toNSString(),
              completion: completion,
            );
    }
    _pending[result] = id;
    return result.future;
  }

  void _stop(GLMapErrorKind kind, String message) {
    final stopped = Map.of(_pending);
    _pending.clear();
    for (final MapEntry(key: result, value: id) in stopped.entries) {
      if (id != 0) {
        _android ? a.GLRouteRequest.cancel(id) : i.GLRouteRequest.cancel(id);
      }
      result.completeError(GLMapException(kind, message));
    }
  }
}
