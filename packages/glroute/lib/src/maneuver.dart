part of 'route.dart';

/// One step of a route: what to do, where, and the texts that say it.
///
/// A maneuver belongs to its route and becomes unusable when the route is disposed.
class GLRouteManeuver extends _Handle {
  GLRouteManeuver._(super.native, this._route, this._position);

  final GLRoute _route;

  /// The position in [GLRoute.maneuvers].
  final int _position;

  a.GLRouteManeuver get _a => _n as a.GLRouteManeuver;
  i.GLRouteManeuver get _i => _n as i.GLRouteManeuver;

  GLManeuverType get type =>
      _maneuverType(_android ? _a.type$1 : _i.type.value);

  /// The position in [GLRoute.maneuvers].
  int get index => _android ? _a.index : _i.index;

  /// Length in metres.
  double get length => _android ? _a.length : _i.length;

  /// Estimated time along the maneuver in seconds; NaN when the route does not tell it.
  double get time => _android ? _a.time : _i.time;

  /// A short text for a screen, such as `Exit 3A → AZ 202 Loop East`.
  String? get shortInstruction => _android
      ? _textA(_a.getInstruction(0))
      : _text(_i.shortInstruction?.toDartString());

  /// A text for a screen, such as `Take exit 3A onto AZ 202 Loop East.`.
  String? get transitionInstruction => _android
      ? _textA(_a.getInstruction(1))
      : _text(_i.transitionInstruction?.toDartString());

  /// A text to speak right before the maneuver, such as `Take exit 3A onto Arizona 202 Loop East.`.
  String? get verbalPreTransitionInstruction => _android
      ? _textA(_a.getInstruction(2))
      : _text(_i.verbalPreTransitionInstruction?.toDartString());

  /// A text to speak ahead of the maneuver as an alert, such as `Take exit 3A.`.
  String? get verbalTransitionInstruction => _android
      ? _textA(_a.getInstruction(3))
      : _text(_i.verbalTransitionInstruction?.toDartString());

  /// A text to speak right after the maneuver, such as `Continue for 1 kilometer.`.
  String? get verbalPostTransitionInstruction => _android
      ? _textA(_a.getInstruction(4))
      : _text(_i.verbalPostTransitionInstruction?.toDartString());

  GLMapPoint get startPoint =>
      _android ? _pointA(_a.startPoint) : _pointI(_i.startPoint);

  GLMapPoint get endPoint =>
      _android ? _pointA(_a.endPoint) : _pointI(_i.endPoint);

  /// The exit to take after entering a roundabout, counted from 1; null when the maneuver has none.
  int? get roundaboutExitCount {
    final count = _android ? _a.roundaboutExitCount : _i.roundaboutExitCount;
    // The SDK marks no exit with 0 in a built route and with the largest 32-bit number in a parsed one.
    return count <= 0 || count >= 0xFFFFFFFF ? null : count;
  }

  /// The line of the leg of the route the maneuver lies on. The caller disposes the result.
  ///
  /// The points from [lineStartIndex] to [lineEndIndex], both included, are those of the maneuver.
  GLMapVectorObject line() => _android
      // The Android maneuver keeps the object and returns it again.
      ? GLMapCoreInterop.vectorObject(_a.line!, owned: false)
      : GLMapCoreInterop.vectorObject(_i.line);

  int get lineStartIndex => _android ? _a.lineStartIndex : _i.lineStartIndex;
  int get lineEndIndex => _android ? _a.lineEndIndex : _i.lineEndIndex;

  /// The number of lanes the road has at the maneuver; 0 when unknown.
  int get lanesCount => _android ? _a.lanesCount : _i.lanesCount;

  /// The directions the arrows of a lane show; lanes count from 0 at the left.
  Set<GLRouteTurnLane> turnDirectionsAtLane(int lane) {
    RangeError.checkValidIndex(lane, null, 'lane', lanesCount);
    return _lanes(
      _android
          ? _a.getTurnDirectionsAtLane(lane)
          : _i.turnDirectionsAtLane(lane),
    );
  }

  /// The directions of a lane that follow the route; later the traveller may still have to change lanes.
  Set<GLRouteTurnLane> validTurnAtLane(int lane) {
    RangeError.checkValidIndex(lane, null, 'lane', lanesCount);
    return _lanes(
      _android ? _a.getValidTurnAtLane(lane) : _i.validTurnAtLane(lane),
    );
  }

  /// The directions of a lane that follow the route without another change of lanes.
  Set<GLRouteTurnLane> activeTurnAtLane(int lane) {
    RangeError.checkValidIndex(lane, null, 'lane', lanesCount);
    return _lanes(
      _android ? _a.getActiveTurnAtLane(lane) : _i.activeTurnAtLane(lane),
    );
  }

  void _release() {
    final handle = _handle;
    if (handle == null) return;
    _handle = null;
    GLMapCoreInterop.release(handle);
  }
}
