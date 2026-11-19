part of 'core.dart';

/// The native side of Core objects, for the GLMap plugin packages.
abstract final class GLMapCoreInterop {
  static bool get isAndroid => _android;

  /// Android pixels per logical pixel; 1 on iOS.
  static double get screenScale => _screenScale;

  /// The JObject (Android) or ObjCObject (iOS) of a Core object.
  static Object handle(GLNativeObject object) => (object as _Native)._n;

  static void release(Object handle) => _release(handle);
  static bool same(Object? first, Object? second) => _same(first, second);
  static int hash(Object? handle) => _hash(handle);

  static GLMapViewState viewState(Object native) => GLMapViewState._(native);
  static GLMapVectorObject vectorObject(Object native) =>
      GLMapVectorObject._(native);
  static GLMapBitmap bitmap(Object native) => _android
      ? GLMapBitmap._fromA(native as a.Bitmap, _screenScale)
      : GLMapBitmap._fromI(native as i.UIImage);
  static GLMapLocaleSettings localeSettings(
    Object native,
    List<String> localesOrder,
    GLUnitSystem unitSystem,
  ) => GLMapLocaleSettings._(native, localesOrder, unitSystem);
}
