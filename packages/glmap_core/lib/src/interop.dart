part of 'core.dart';

/// The native side of Core objects, for the GLMap plugin packages.
abstract final class GLMapCoreInterop {
  static bool get isAndroid => _android;

  /// Android pixels per logical pixel; 1 on iOS.
  static double get screenScale => _screenScale;

  /// Throws a [GLMapException] of kind notInitialized before [GLMapManager.initialize].
  static void checkInitialized() => GLMapManager._check();

  /// The JObject (Android) or ObjCObject (iOS) of a Core object.
  static Object handle(GLNativeObject object) => (object as _Native)._n;

  static void release(Object handle) => _release(handle);
  static bool same(Object? first, Object? second) => _same(first, second);
  static int hash(Object? handle) => _hash(handle);

  static GLMapViewState viewState(Object native) => GLMapViewState._(native);

  /// [owned] is false for a Java object that another native object keeps and returns again.
  static GLMapVectorObject vectorObject(Object native, {bool owned = true}) =>
      GLMapVectorObject._(native, owned: owned);
  static GLMapTrackData trackData(Object native, {bool owned = true}) =>
      GLMapTrackData._(native, owned: owned);
  static GLMapVectorObjectList vectorObjectList(Object native) =>
      GLMapVectorObjectList._(native);

  /// Copies a native GLMapValue and releases it.
  static GLMapValue? value(Object? native) => native == null
      ? null
      : _android
      ? GLMapValue._fromA(native as a.GLMapValue)
      : GLMapValue._fromI(i.GLMapValue.as(native as objc.ObjCObject));

  /// Converts a native GLMapError (Android) or NSError (iOS) and releases it.
  static GLMapException error(Object native) => _android
      ? _androidError(native as a.GLMapError)
      : _iosError(objc.NSError.as(native as objc.ObjCObject));
  static GLMapBitmap bitmap(Object native) => _android
      ? GLMapBitmap._fromA(native as a.Bitmap, _screenScale)
      : GLMapBitmap._fromI(native as i.UIImage);
  static GLMapLocaleSettings localeSettings(
    Object native,
    List<String> localesOrder,
    GLUnitSystem unitSystem,
  ) => GLMapLocaleSettings._(native, localesOrder, unitSystem);
}
