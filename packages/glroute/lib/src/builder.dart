part of 'route.dart';

/// Builds a route from lines and instructions of the application, without a routing engine.
///
/// Add the target points, then the maneuvers in travel order. The setters and [addLane]
/// work on the maneuver added last.
class GLRouteBuilder extends _RouteNative {
  GLRouteBuilder() : super(_create());

  static Object _create() {
    _check();
    return _android
        ? a.GLRouteNative.createBuilder()!
        : i.GLRouteBuilder.alloc().init();
  }

  a.GLRouteBuilder get _a => _n as a.GLRouteBuilder;
  i.GLRouteBuilder get _i => _n as i.GLRouteBuilder;

  /// Sets the language of the instructions as a two-letter code, such as `en`.
  void setLanguage(String language) {
    if (_android) {
      final text = language.toJString();
      _a.language = text;
      text.release();
    } else {
      _i.setLanguage(language.toNSString());
    }
  }

  /// Adds a point the route goes through; see [GLRoute.targetPoint].
  void addTargetPoint(GLRoutePoint point) => _android
      ? a.GLRouteNative.addTargetPoint(
          _a,
          point.point.lat,
          point.point.lon,
          point.heading,
          point.type.index,
        )
      : _i.addTargetPoint(_iRoutePoint(point));

  /// Adds a maneuver with the line it follows; [heights] has one height in metres for each point.
  ///
  /// A line that starts where the line before it ends continues the leg; a start maneuver begins a new leg.
  void addManeuver(
    GLManeuverType type,
    List<GLMapPoint> points, {
    List<double>? heights,
  }) {
    if (points.isEmpty || heights != null && heights.length != points.length) {
      throw const GLMapException(
        _invalid,
        'A maneuver needs points and, when given, one height for each point',
      );
    }
    final count = points.length;
    if (_android) {
      final builder = _a;
      final xy = jni.JDoubleArray(count * 2);
      for (var n = 0; n < count; n++) {
        xy[n * 2] = points[n].x;
        xy[n * 2 + 1] = points[n].y;
      }
      final values = heights == null
          ? null
          : (jni.JFloatArray(count)..setRange(0, count, heights));
      a.GLRouteNative.addManeuver(builder, type.index, xy, values);
      xy.release();
      values?.release();
      return;
    }
    final builder = _i;
    final xy = calloc<i.GLMapPoint>(count);
    final values = heights == null ? ffi.nullptr : calloc<ffi.Float>(count);
    try {
      for (var n = 0; n < count; n++) {
        (xy + n).ref
          ..x = points[n].x
          ..y = points[n].y;
        if (heights != null) values[n] = heights[n];
      }
      builder.addManeuver(
        i.GLManeuverType.fromValue(type.index),
        points: xy,
        heights: values,
        numberOfPoints: count,
      );
    } finally {
      calloc.free(xy);
      if (heights != null) calloc.free(values);
    }
  }

  /// Adds the lines of a line object as [GLManeuverType.stayStraight] maneuvers and ends them with a destination maneuver.
  void addLine(GLMapVectorObject line) {
    final native = GLMapCoreInterop.handle(line);
    if (line.type != GLMapVectorObjectType.line ||
        _android &&
            !a.GLRouteNative.addLine(_a, native as a.GLMapVectorObject)) {
      throw const GLMapException(_invalid, 'The object is not a line');
    }
    if (!_android) _i.addLine(native as i.GLMapVectorLine);
  }

  /// Sets the time the maneuver takes in seconds.
  void setManeuverTime(double maneuverTime) => _android
      ? _a.maneuverTime = maneuverTime
      : _i.setManeuverTime(maneuverTime);

  /// See [GLRouteManeuver.shortInstruction].
  void setManeuverShortInstruction(String instruction) => _instruction(
    0,
    instruction,
    (text) => _i.setManeuverShortInstruction(text),
  );

  /// See [GLRouteManeuver.transitionInstruction].
  void setManeuverTransitionInstruction(String instruction) => _instruction(
    1,
    instruction,
    (text) => _i.setManeuverTransitionInstruction(text),
  );

  /// See [GLRouteManeuver.verbalPreTransitionInstruction].
  void setManeuverVerbalPreTransitionInstruction(String instruction) =>
      _instruction(
        2,
        instruction,
        (text) => _i.setManeuverVerbalPreTransitionInstruction(text),
      );

  /// See [GLRouteManeuver.verbalTransitionInstruction].
  void setManeuverVerbalTransitionInstruction(String instruction) =>
      _instruction(
        3,
        instruction,
        (text) => _i.setManeuverVerbalTransitionInstruction(text),
      );

  /// See [GLRouteManeuver.verbalPostTransitionInstruction].
  void setManeuverVerbalPostTransitionInstruction(String instruction) =>
      _instruction(
        4,
        instruction,
        (text) => _i.setManeuverVerbalPostTransitionInstruction(text),
      );

  /// [type] is a GLRouteManeuver.InstructionType of the Android SDK.
  void _instruction(
    int type,
    String instruction,
    void Function(objc.NSString) ios,
  ) {
    if (_android) {
      final text = instruction.toJString();
      _a.setManeuverInstruction(type, text);
      text.release();
    } else {
      ios(instruction.toNSString());
    }
  }

  /// Adds a lane to the maneuver, from the left: the directions its arrows show, and those
  /// of them that follow the route at first ([valid]) and without another change of lanes ([active]).
  void addLane(
    Set<GLRouteTurnLane> directions, {
    Set<GLRouteTurnLane> valid = const {},
    Set<GLRouteTurnLane> active = const {},
  }) => _android
      ? _a.addLane(_laneMask(directions), _laneMask(valid), _laneMask(active))
      : _i.addLane(
          _laneMask(directions),
          valid: _laneMask(valid),
          active: _laneMask(active),
        );

  /// Returns the route and starts a new one, or returns null when the maneuvers do not make a route. The caller disposes the route.
  GLRoute? build() {
    final Object? route = _android ? _a.build() : _i.build();
    if (route == null) return null;
    if (_android) {
      // The Android builder goes on writing into the route it has built, so it is replaced.
      final used = _handle!;
      _handle = a.GLRouteNative.createBuilder();
      GLMapCoreInterop.release(used);
    }
    return GLRoute._(route);
  }
}
