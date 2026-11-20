part of 'search.dart';

final bool _android = GLMapCoreInterop.isAndroid;

/// The search SDK is loaded by `GLMapManager.initialize`.
void _check() => GLMapCoreInterop.checkInitialized();

abstract class _SearchNative implements GLNativeObject {
  _SearchNative(Object native) : _handle = native;
  Object? _handle;

  Object get _n => _handle ?? (throw _disposed);

  /// A value the wrapper keeps, unless the object has been disposed.
  T _live<T>(T value) => _handle == null ? throw _disposed : value;

  GLMapException get _disposed =>
      GLMapException(GLMapErrorKind.disposed, '$runtimeType has been disposed');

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

a.GLMapVectorObject _aObject(GLMapVectorObject object) =>
    GLMapCoreInterop.handle(object) as a.GLMapVectorObject;
i.GLMapVectorObject _iObject(GLMapVectorObject object) =>
    GLMapCoreInterop.handle(object) as i.GLMapVectorObject;
a.GLMapLocaleSettings _aLocale(GLMapLocaleSettings settings) =>
    GLMapCoreInterop.handle(settings) as a.GLMapLocaleSettings;
i.GLMapLocaleSettings _iLocale(GLMapLocaleSettings settings) =>
    GLMapCoreInterop.handle(settings) as i.GLMapLocaleSettings;

i.GLMapPoint _iPoint(GLMapPoint point) => ffi.Struct.create<i.GLMapPoint>()
  ..x = point.x
  ..y = point.y;

i.GLMapBBox _iBBox(GLMapBBox box) => ffi.Struct.create<i.GLMapBBox>()
  ..origin = _iPoint(box.origin)
  ..size = _iPoint(box.size);

GLMapVectorObject? _object(Object? native) =>
    native == null ? null : GLMapCoreInterop.vectorObject(native);

GLMapVectorObjectList? _objects(Object? native) =>
    native == null ? null : GLMapCoreInterop.vectorObjectList(native);

List<GLMapVectorObject> _objectsA(jni.JArray<jni.JObject?>? array) {
  if (array == null) return [];
  final result = [
    for (var n = 0; n < array.length; n++)
      GLMapCoreInterop.vectorObject(array[n]!),
  ];
  array.release();
  return result;
}

List<GLMapVectorObject> _objectsI(objc.NSArray? array) => [
  if (array != null)
    for (var n = 0; n < array.count; n++)
      GLMapCoreInterop.vectorObject(array.objectAtIndex(n)),
];

List<GLMapValue> _valuesA(jni.JArray<jni.JObject?>? array) {
  if (array == null) return [];
  final result = [
    for (var n = 0; n < array.length; n++) ?GLMapCoreInterop.value(array[n]),
  ];
  array.release();
  return result;
}

List<GLMapValue> _valuesI(objc.NSArray? array) => [
  if (array != null)
    for (var n = 0; n < array.count; n++)
      ?GLMapCoreInterop.value(array.objectAtIndex(n)),
];

List<String> _stringsA(jni.JArray<jni.JString?>? array) {
  if (array == null) return [];
  final result = [
    for (var n = 0; n < array.length; n++)
      ?array[n]?.toDartString(releaseOriginal: true),
  ];
  array.release();
  return result;
}

/// A Java string array; the caller releases it.
jni.JArray<jni.JString> _aStrings(Iterable<String> values) {
  final strings = [for (final value in values) value.toJString()];
  final array = jni.JArray.of(jni.JString.type, strings);
  for (final string in strings) {
    string.release();
  }
  return array;
}

/// A Java array of the filters, or null for none; the caller releases it.
jni.JArray<a.GLSearchFilter>? _aFilters(List<GLSearchFilter>? filters) =>
    filters == null
    ? null
    : jni.JArray.of(a.GLSearchFilter.type, [
        for (final filter in filters) filter._a,
      ]);

objc.NSArray? _iFilters(List<GLSearchFilter>? filters) {
  if (filters == null) return null;
  final array = objc.NSMutableArray();
  for (final filter in filters) {
    array.addObject(filter._i);
  }
  return array;
}
