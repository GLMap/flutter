part of 'core.dart';

final bool _android = Platform.isAndroid;

/// A wrapper that owns one native object.
abstract class GLNativeObject {
  /// Whether [dispose] has been called.
  bool get isDisposed;

  /// Releases the native object. Idempotent; any other call after it throws.
  void dispose();
}

abstract class _Native implements GLNativeObject {
  _Native(Object native, {this._owned = true}) : _handle = native;
  Object? _handle;

  /// False for a Java object that another native object keeps: [dispose] drops the reference only.
  final bool _owned;

  Object get _n =>
      _handle ??
      (throw GLMapException(
        GLMapErrorKind.disposed,
        '$runtimeType has been disposed',
      ));

  @override
  bool get isDisposed => _handle == null;

  @override
  void dispose() {
    final handle = _handle;
    if (handle == null) return;
    _handle = null;
    _owned ? _release(handle) : _unref(handle);
  }

  @override
  bool operator ==(Object other) =>
      other is _Native && _same(_handle, other._handle);

  @override
  int get hashCode => _hash(_handle);
}

bool _same(Object? first, Object? second) {
  if (first == null || second == null) return identical(first, second);
  if (first is objc.ObjCObject) {
    return second is objc.ObjCObject && objc.NSObject.as(first).isEqual(second);
  }
  return second is jni.JObject &&
      a.GLMapCoreNative.same(first as jni.JObject, second);
}

int _hash(Object? handle) => handle == null
    ? 0
    : handle is objc.ObjCObject
    ? objc.NSObject.as(handle).hash
    : a.GLMapCoreNative.hash(handle as jni.JObject);

void _release(Object handle) {
  if (handle is jni.JObject) {
    if (handle.isA(a.GLNativeObject.type)) {
      (handle as a.GLNativeObject).dispose();
    }
    handle.release();
  } else {
    (handle as objc.ObjCObject).ref.release();
  }
}

/// Drops the reference to a native object without ending the life of a Java object.
void _unref(Object handle) => handle is jni.JObject
    ? handle.release()
    : (handle as objc.ObjCObject).ref.release();

String _dart(jni.JString? value) => value!.toDartString(releaseOriginal: true);

double _density = 0;

/// Android pixels per logical pixel; 1 on iOS, where the SDK works in points.
double get _screenScale => !_android
    ? 1
    : _density != 0
    ? _density
    : _density = a.GLMapCoreNative.density();
