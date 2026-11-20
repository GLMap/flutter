part of 'route.dart';

/// A route: its line, its maneuvers, its length and its duration.
///
/// A route comes from a [GLRouteRequest], a [GLRouteBuilder] or [GLRoute.fromJSON].
/// Its [maneuvers] and [alternates] belong to it and are released with it.
class GLRoute extends _RouteNative {
  GLRoute._(super.native, {this._alternate = false});

  /// Reads a route from the text of [toJSON] or from an answer of the Valhalla routing engine.
  ///
  /// Throws a [GLMapException] when the text is not a route.
  factory GLRoute.fromJSON(String json) {
    _check();
    final Object? native;
    if (_android) {
      final text = json.toJString();
      native = a.GLRoute.ParseFromJSON(text);
      text.release();
    } else {
      native = i.GLRoute.alloc().initWithJSON(json.toNSString());
    }
    return GLRoute._(
      native ?? (throw const GLMapException(_invalid, 'Invalid route JSON')),
    );
  }

  /// An alternate lives as long as the route it came with.
  final bool _alternate;
  List<GLRouteManeuver>? _maneuvers;
  List<GLRoute>? _alternates;

  /// The height requests that have not ended, with the native id of each.
  final _heights = <Completer<GLRouteElevation>, int>{};

  a.GLRoute get _a => _n as a.GLRoute;
  i.GLRoute get _i => _n as i.GLRoute;

  /// Length in metres.
  double get length => _android ? _a.length : _i.length;

  /// Estimated duration in seconds.
  double get duration => _android ? _a.duration : _i.duration;

  /// The box around the line of the route.
  GLMapBBox get bbox =>
      _android ? _bboxA(a.GLRouteNative.bbox(_a)!) : _bboxI(_i.bbox);

  /// The number of legs: the parts of the route between its stops.
  int get legsCount => _android ? _a.numberOfLegs : _i.legsCount;

  /// Length of a leg in metres.
  double lengthOfLeg(int index) {
    RangeError.checkValidIndex(index, null, 'index', legsCount);
    return _android ? _a.getLengthOfLeg(index) : _i.lengthOfLeg(index);
  }

  /// Duration of a leg in seconds.
  double durationOfLeg(int index) {
    RangeError.checkValidIndex(index, null, 'index', legsCount);
    return _android ? _a.getDurationOfLeg(index) : _i.durationOfLeg(index);
  }

  /// The number of points the route was asked to go through.
  int get targetPointsCount =>
      _android ? _a.numberOfTargetPoints : _i.targetPointsCount;

  /// A point the route was asked to go through, in the order of the route.
  GLRoutePoint targetPoint(int index) {
    RangeError.checkValidIndex(index, null, 'index', targetPointsCount);
    if (_android) {
      final point = _a.getTargetPoint(index)!;
      final result = GLRoutePoint._(
        GLMapGeoPoint(point.lat, point.lon),
        point.heading,
        GLRoutePointType.values[point.type$1],
        point.originalIndex,
      );
      point.release();
      return result;
    }
    final point = _i.targetPointAtIndex(index);
    return GLRoutePoint._(
      GLMapGeoPoint(point.pt.lat, point.pt.lon),
      point.heading,
      GLRoutePointType.values[point.typeAsInt],
      point.originalIndex,
    );
  }

  /// The maneuvers of the route in travel order.
  List<GLRouteManeuver> get maneuvers {
    final native = _n;
    final known = _maneuvers;
    if (known != null) return known;
    final List<GLRouteManeuver> result;
    if (_android) {
      final array = (native as a.GLRoute).maneuvers;
      result = [
        for (var n = 0; n < array.length; n++)
          GLRouteManeuver._(array[n]!, this, n),
      ];
      array.release();
    } else {
      final array = (native as i.GLRoute).allManeuvers;
      result = [
        for (var n = 0; n < array.count; n++)
          GLRouteManeuver._(array.objectAtIndex(n), this, n),
      ];
    }
    return _maneuvers = List.unmodifiable(result);
  }

  /// The maneuver after [maneuver], or null after the last one and for a maneuver of another route.
  GLRouteManeuver? nextManeuver(GLRouteManeuver maneuver) =>
      _neighbour(maneuver, 1);

  /// The maneuver before [maneuver], or null before the first one and for a maneuver of another route.
  GLRouteManeuver? previousManeuver(GLRouteManeuver maneuver) =>
      _neighbour(maneuver, -1);

  GLRouteManeuver? _neighbour(GLRouteManeuver maneuver, int step) {
    final all = maneuvers;
    final index = maneuver._position + step;
    return identical(maneuver._route, this) && index >= 0 && index < all.length
        ? all[index]
        : null;
  }

  /// The language of the instructions, or null when the route does not tell it.
  String? get language =>
      _android ? _textA(_a.language) : _text(_i.language?.toDartString());

  /// The other routes that answered the same request.
  List<GLRoute> get alternates {
    final native = _n;
    final known = _alternates;
    if (known != null) return known;
    final List<GLRoute> result;
    if (_android) {
      final array = (native as a.GLRoute).alternates;
      result = [
        for (var n = 0; n < array.length; n++)
          GLRoute._(array[n]!, alternate: true),
      ];
      array.release();
    } else {
      final array = (native as i.GLRoute).alternates;
      result = [
        if (array != null)
          for (var n = 0; n < array.count; n++)
            GLRoute._(array.objectAtIndex(n), alternate: true),
      ];
    }
    return _alternates = List.unmodifiable(result);
  }

  /// The heights of the points of the route, once a [GLRouteElevation] request has stored them. The caller disposes the result.
  GLRouteElevation? get heightData {
    final Object? native = _android ? _a.heightData : _i.heightData;
    return native == null ? null : GLRouteElevation._(native);
  }

  /// The line of the route in one colour, for a track on a map. The caller disposes the result.
  GLMapTrackData trackData(Color color) {
    final Object? native = _android
        ? _a.getTrackData(color.toARGB32().toSigned(32))
        : _i.trackDataWithColor(_iColor(color));
    // The Android route keeps the object and returns it again for the same colour.
    return GLMapCoreInterop.trackData(
      native ??
          (throw const GLMapException(
            GLMapErrorKind.system,
            'The route has no line',
          )),
      owned: !_android,
    );
  }

  /// The points of the line of the route as packed x, y pairs in internal map units.
  Float64List points() {
    if (_android) {
      final values = a.GLRouteNative.points(_a)!;
      final result = Float64List(values.length)
        ..setAll(0, values.getRange(0, values.length));
      values.release();
      return result;
    }
    final route = _i;
    final count = route.numberOfPoints() * 2;
    final result = Float64List(count);
    if (count == 0) return result;
    final data = malloc<ffi.Double>(count);
    try {
      i.GLRouteFlutterNative.copyPointsOfRoute(route, to: data);
      result.setAll(0, data.asTypedList(count));
    } finally {
      malloc.free(data);
    }
    return result;
  }

  /// [instruction] with the distance in metres before it, such as `In 200 meters, turn right.`, in the language and units of the route.
  String? approachAlert(String instruction, double distance) {
    if (_android) {
      final text = instruction.toJString();
      final result = _a.getApproachAlert(text, distance);
      text.release();
      return _textA(result);
    }
    return _text(
      _i
          .getApproachAlert(instruction.toNSString(), distance: distance)
          ?.toDartString(),
    );
  }

  /// The route with its [alternates] as a text for [GLRoute.fromJSON].
  String toJSON() => _android
      ? _a.toJSON()?.toDartString(releaseOriginal: true) ?? ''
      : _i.toJSON().toDartString();

  /// Releases the route with its maneuvers and alternates; its height requests are cancelled.
  ///
  /// An alternate only becomes unusable: it is released with the route it came with.
  @override
  void dispose() {
    final handle = _handle;
    if (handle == null) return;
    GLRouteElevation._stop(
      this,
      GLMapErrorKind.disposed,
      'GLRoute has been disposed',
    );
    for (final maneuver in _maneuvers ?? const <GLRouteManeuver>[]) {
      maneuver._release();
    }
    if (_alternate) {
      _released = handle;
      _handle = null;
      return;
    }
    // Android keeps the alternates alive until the garbage collector finds the route.
    final alternates = _alternates ?? (_android ? this.alternates : const []);
    _handle = null;
    for (final alternate in alternates) {
      alternate.dispose();
      GLMapCoreInterop.release(alternate._released!);
    }
    GLMapCoreInterop.release(handle);
  }

  /// The native object of a disposed alternate, until its route releases it.
  Object? _released;
}
