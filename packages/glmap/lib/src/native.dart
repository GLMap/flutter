part of 'map.dart';

final bool _android = GLMapCoreInterop.isAndroid;

/// Android pixels per logical pixel; 1 on iOS.
final double _s = GLMapCoreInterop.screenScale;

GLMapException _disposedObject(Object owner) => GLMapException(
  GLMapErrorKind.disposed,
  '${owner.runtimeType} has been disposed',
);

abstract class _MapNative implements GLNativeObject {
  _MapNative(Object native) : _handle = native;
  Object? _handle;

  Object get _n => _handle ?? (throw _disposedObject(this));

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

/// How a draw object update ended.
enum GLMapDrawObjectUpdateResult {
  /// The prepared data is installed; it is not necessarily on screen yet.
  ready,

  /// A newer update replaced this one before it was prepared.
  superseded,

  /// The object was removed or released before the update was prepared.
  cancelled,

  /// Preparation failed; the previous data stays.
  failed,
}

/// Easing of an animation.
enum GLMapTransitionFunction { instant, linear, easeIn, easeOut, easeInOut }

/// Whether a camera animation flies: zooms out, moves and zooms in.
enum GLFlyToMode { disabled, continued, enabled }

/// How a drawable follows the map transformation.
enum GLMapTransformMode { off, custom, screen }

/// A corner or edge of the map view.
enum GLMapPlacement {
  topLeft,
  topCenter,
  topRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
  hidden,
}

/// Loading state of the tile under the map center.
enum GLMapTileState { noData, updating, hasData }

a.MapPoint _aPoint(GLMapPoint point) => a.MapPoint.new$1(point.x, point.y);

GLMapPoint _pointA(a.MapPoint point) {
  final result = GLMapPoint(point.x, point.y);
  point.release();
  return result;
}

a.GLMapBBox _aBBox(GLMapBBox box) =>
    a.GLMapBBox.new$1(box.origin.x, box.origin.y, box.size.x, box.size.y);

GLMapBBox _bboxA(a.GLMapBBox box) {
  final result = GLMapBBox(
    GLMapPoint(box.origin_x, box.origin_y),
    GLMapPoint(box.size_x, box.size_y),
  );
  box.release();
  return result;
}

i.GLMapPoint _iPoint(GLMapPoint point) => ffi.Struct.create<i.GLMapPoint>()
  ..x = point.x
  ..y = point.y;
GLMapPoint _pointI(i.GLMapPoint point) => GLMapPoint(point.x, point.y);

i.GLMapGeoPoint _iGeo(GLMapGeoPoint point) =>
    ffi.Struct.create<i.GLMapGeoPoint>()
      ..lat = point.lat
      ..lon = point.lon;

i.GLMapBBox _iBBox(GLMapBBox box) => ffi.Struct.create<i.GLMapBBox>()
  ..origin = _iPoint(box.origin)
  ..size = _iPoint(box.size);
GLMapBBox _bboxI(i.GLMapBBox box) => GLMapBBox(
  GLMapPoint(box.origin.x, box.origin.y),
  GLMapPoint(box.size.x, box.size.y),
);

objc.CGPoint _iOffset(Offset point) => ffi.Struct.create<objc.CGPoint>()
  ..x = point.dx
  ..y = point.dy;

i.UIEdgeInsets _iInsets(EdgeInsets insets) =>
    ffi.Struct.create<i.UIEdgeInsets>()
      ..top = insets.top
      ..left = insets.left
      ..bottom = insets.bottom
      ..right = insets.right;

a.Rect _aInsets(EdgeInsets insets) => a.Rect.new$2(
  (insets.left * _s).round(),
  (insets.top * _s).round(),
  (insets.right * _s).round(),
  (insets.bottom * _s).round(),
);

int _aColor(Color color) => color.toARGB32().toSigned(32);
Color _colorA(int argb) => Color(argb.toUnsigned(32));

i.GLMapColor _iColor(Color color) {
  final argb = color.toARGB32();
  return ffi.Struct.create<i.GLMapColor>()
    ..color =
        (argb & 0xFF00FF00) | ((argb & 0xFF) << 16) | ((argb >> 16) & 0xFF);
}

Color _colorI(i.GLMapColor color) {
  final abgr = color.color;
  return Color(
    (abgr & 0xFF00FF00) | ((abgr & 0xFF) << 16) | ((abgr >> 16) & 0xFF),
  );
}

/// The native completion of a draw object update that settles [result].
Object _completion(Completer<GLMapDrawObjectUpdateResult> result) {
  void complete(int value) {
    if (!result.isCompleted) {
      result.complete(GLMapDrawObjectUpdateResult.values[value]);
    }
  }

  if (!_android) {
    return i.ObjCBlock_ffiVoid_GLMapDrawObjectUpdateResult.listener(
      (value) => complete(value.value),
    );
  }
  final callback = a.GLMapNative$IntCallback.implement(
    a.$GLMapNative$IntCallback(call: complete, call$async: true),
  );
  final completion = a.GLMapNative.updateCompletion(callback)!;
  callback.release();
  return completion;
}

a.Bitmap _aBitmap(GLMapBitmap image) =>
    GLMapCoreInterop.handle(image) as a.Bitmap;
i.UIImage _iImage(GLMapBitmap image) =>
    GLMapCoreInterop.handle(image) as i.UIImage;
a.GLMapVectorStyle _aStyle(GLMapVectorStyle style) =>
    GLMapCoreInterop.handle(style) as a.GLMapVectorStyle;
i.GLMapVectorStyle _iStyle(GLMapVectorStyle style) =>
    GLMapCoreInterop.handle(style) as i.GLMapVectorStyle;
a.GLMapVectorCascadeStyle _aCascade(GLMapVectorCascadeStyle style) =>
    GLMapCoreInterop.handle(style) as a.GLMapVectorCascadeStyle;
i.GLMapVectorCascadeStyle _iCascade(GLMapVectorCascadeStyle style) =>
    GLMapCoreInterop.handle(style) as i.GLMapVectorCascadeStyle;
