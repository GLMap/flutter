part of 'map.dart';

/// A running or finished animation started by [GLMapController.animate].
class GLMapAnimation {
  GLMapAnimation._(this._map);
  final GLMapController _map;
  final _completion = Completer<bool>();
  Object? _native;

  static GLMapAnimation? _current;

  Object get _n =>
      _native ??
      (throw const GLMapException(
        GLMapErrorKind.disposed,
        'The animation has finished',
      ));
  a.GLMapAnimation get _a => _n as a.GLMapAnimation;
  i.GLMapAnimation get _i => _n as i.GLMapAnimation;

  /// Completes with true when the duration elapsed, with false when the animation was interrupted.
  Future<bool> get finished => _completion.future;

  /// Duration in seconds.
  double get duration => _android ? _a.duration : _i.duration;
  set duration(double value) =>
      _android ? _a.duration = value : _i.duration = value;

  GLMapTransitionFunction get transition =>
      GLMapTransitionFunction.values[_android
          ? _a.transition
          : _i.transition.value];
  set transition(GLMapTransitionFunction value) => _android
      ? _a.transition = value.index
      : _i.transition = i.GLMapTransitionFunction.fromValue(value.index);

  GLFlyToMode get flyToMode =>
      GLFlyToMode.values[_android ? _a.flyToMode : _i.flyToMode.value];
  set flyToMode(GLFlyToMode value) => _android
      ? _a.flyToMode = value.index
      : _i.flyToMode = i.GLFlyToMode.fromValue(value.index);

  /// The map point that keeps its place on screen while zoom and angle change.
  set focusPoint(GLMapPoint value) {
    if (_android) {
      final point = _aPoint(value);
      _a.focusPoint = point;
      point.release();
    } else {
      _i.focusPoint = _iPoint(value);
    }
  }

  /// Stops the animation; [setFinalValues] jumps to the target values.
  void cancel({bool setFinalValues = false}) {
    if (_native == null || _map._disposed) return;
    _android ? _a.cancel(setFinalValues) : _i.cancel(setFinalValues);
  }

  void _finish(bool finished) {
    if (_completion.isCompleted) return;
    _completion.complete(finished);
    _map._animations.remove(this);
    final native = _native;
    _native = null;
    if (native is jni.JObject) native.release();
  }
}
