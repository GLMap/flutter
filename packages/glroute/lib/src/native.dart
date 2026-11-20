part of 'route.dart';

final bool _android = GLMapCoreInterop.isAndroid;

/// The route SDK is loaded by `GLMapManager.initialize`.
void _check() => GLMapCoreInterop.checkInitialized();

/// A reference to one native object; it is gone after the release.
abstract class _Handle {
  _Handle(Object native) : _handle = native;
  Object? _handle;

  Object get _n =>
      _handle ??
      (throw GLMapException(
        GLMapErrorKind.disposed,
        '$runtimeType has been disposed',
      ));
}

abstract class _RouteNative extends _Handle implements GLNativeObject {
  _RouteNative(super.native);

  @override
  bool get isDisposed => _handle == null;

  @override
  void dispose() {
    final handle = _handle;
    if (handle == null) return;
    _handle = null;
    GLMapCoreInterop.release(handle);
  }
}

const _invalid = GLMapErrorKind.invalidArgument;

/// Null for the empty text the Android SDK returns where the iOS SDK returns none.
String? _text(String? value) => value == null || value.isEmpty ? null : value;

String? _textA(jni.JString? value) =>
    _text(value?.toDartString(releaseOriginal: true));

GLMapPoint _pointA(a.MapPoint point) {
  final result = GLMapPoint(point.x, point.y);
  point.release();
  return result;
}

GLMapBBox _bboxA(a.GLMapBBox box) {
  final result = GLMapBBox(
    GLMapPoint(box.origin_x, box.origin_y),
    GLMapPoint(box.size_x, box.size_y),
  );
  box.release();
  return result;
}

GLMapPoint _pointI(i.GLMapPoint point) => GLMapPoint(point.x, point.y);

GLMapBBox _bboxI(i.GLMapBBox box) => GLMapBBox(
  GLMapPoint(box.origin.x, box.origin.y),
  GLMapPoint(box.size.x, box.size.y),
);

i.GLMapGeoPoint _iGeo(GLMapGeoPoint point) =>
    ffi.Struct.create<i.GLMapGeoPoint>()
      ..lat = point.lat
      ..lon = point.lon;

i.GLRoutePoint _iRoutePoint(GLRoutePoint point) =>
    ffi.Struct.create<i.GLRoutePoint>()
      ..pt = _iGeo(point.point)
      ..heading = point.heading
      ..originalIndex = -1
      ..typeAsInt = point.type.index;

/// ARGB as the ABGR-packed GLMapColor.
i.GLMapColor _iColor(Color color) {
  final argb = color.toARGB32();
  return ffi.Struct.create<i.GLMapColor>()
    ..color =
        (argb & 0xFF00FF00) | ((argb & 0xFF) << 16) | ((argb >> 16) & 0xFF);
}

/// Releases what a native answer brought when nobody waits for it any more.
void _drop(Object? result, Object? error) {
  if (result != null) GLMapCoreInterop.release(result);
  if (error is jni.JObject) error.release();
}
