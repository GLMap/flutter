part of 'core.dart';

/// A tag value of a vector object.
@immutable
class GLMapValue {
  const GLMapValue(this._string, this._float);
  final String? _string;
  final double _float;

  /// The value as text.
  String? asString() => _string;

  /// The value as a number, or NaN when it is not one.
  double asFloat() => _float;

  static GLMapValue? _fromA(a.GLMapValue? value) {
    if (value == null) return null;
    final result = GLMapValue(
      value.asString()?.toDartString(releaseOriginal: true),
      value.asFloat(),
    );
    value
      ..dispose()
      ..release();
    return result;
  }

  static GLMapValue? _fromI(i.GLMapValue? value) => value == null
      ? null
      : GLMapValue(value.asString()?.toDartString(), value.asFloat());

  @override
  bool operator ==(Object other) =>
      other is GLMapValue && other._string == _string && other._float == _float;
  @override
  int get hashCode => Object.hash(_string, _float);
  @override
  String toString() => _string ?? '$_float';
}

enum GLMapVectorObjectType {
  unknown(0),
  point(1),
  line(2),
  polygon(4),
  relation(8);

  const GLMapVectorObjectType(this.value);
  final int value;
}

/// A geometry with tags.
class GLMapVectorObject extends _Native {
  GLMapVectorObject._(super.native, {super.owned});

  /// Parses GeoJSON; throws a [GLMapException] when the text is not valid.
  static GLMapVectorObjectList createFromGeoJSON(String geoJson) {
    if (_android) {
      final text = geoJson.toJString();
      final result = a.GLMapVectorObject.createFromGeoJSONOrError(text);
      text.release();
      if (result != null && result.isA(a.GLMapVectorObjectList.type)) {
        return GLMapVectorObjectList._(result);
      }
      throw result == null
          ? const GLMapException(
              GLMapErrorKind.invalidArgument,
              'Invalid GeoJSON',
            )
          : _androidError(
              result as a.GLMapError,
              GLMapErrorKind.invalidArgument,
            );
    }
    final (list, error) = _catching(
      () => i.GLMapVectorObject.createVectorObjectsFromGeoJSON(
        geoJson.toNSString(),
      ),
    );
    if (list != null) return GLMapVectorObjectList._(list);
    throw error == null
        ? const GLMapException(
            GLMapErrorKind.invalidArgument,
            'Invalid GeoJSON',
          )
        : _iosError(error, GLMapErrorKind.invalidArgument);
  }

  static GLMapVectorObject createPoint(GLMapPoint point) {
    if (_android) {
      final source = _aPoint(point);
      final result = a.GLMapVectorObject.createPoint(source);
      source.release();
      return GLMapVectorObject._(result);
    }
    return GLMapVectorObject._(
      i.GLMapVectorPoint.alloc().init$1(_iPoint(point)),
    );
  }

  static GLMapVectorObject createGeoPoint(GLMapGeoPoint point) =>
      createPoint(GLMapPoint.fromGeoPoint(point));

  /// A line through [points].
  static GLMapVectorObject createLine(List<GLMapPoint> points) =>
      _build((builder) => builder.addLine(points));

  static GLMapVectorObject createGeoLine(List<GLMapGeoPoint> points) =>
      _build((builder) => builder.addGeoLine(points));

  /// A polygon from its rings: the outer ring first, then the holes.
  static GLMapVectorObject createPolygon(List<List<GLMapPoint>> rings) =>
      _build((builder) {
        builder.beginPolygon();
        rings.forEach(builder.addLine);
      });

  static GLMapVectorObject createGeoPolygon(List<List<GLMapGeoPoint>> rings) =>
      _build((builder) {
        builder.beginPolygon();
        rings.forEach(builder.addGeoLine);
      });

  static GLMapVectorObject _build(void Function(GeometryBuilder) fill) {
    final builder = GeometryBuilder();
    try {
      fill(builder);
      return builder.build() ??
          (throw const GLMapException(
            GLMapErrorKind.invalidArgument,
            'Geometry needs at least one valid line',
          ));
    } finally {
      builder.dispose();
    }
  }

  a.GLMapVectorObject get _a => _n as a.GLMapVectorObject;
  i.GLMapVectorObject get _i => _n as i.GLMapVectorObject;

  GLMapVectorObjectType get type {
    final value = _android ? _a.type$1 : _i.type;
    return GLMapVectorObjectType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => GLMapVectorObjectType.unknown,
    );
  }

  /// A representative point: the point itself, or a point of the geometry.
  GLMapPoint get point => _android ? _pointA(_a.point()) : _pointI(_i.point);

  GLMapBBox get bbox => _android ? _bboxA(_a.bBox) : _bboxI(_i.bbox);

  String asGeoJSON() =>
      _android ? _dart(_a.asGeoJSON()) : _i.asGeoJSON().toDartString();

  GLMapValue? valueForKey(String key) {
    if (!_android) return GLMapValue._fromI(_i.valueForKey(key.toNSString()));
    final name = key.toJString();
    final result = GLMapValue._fromA(_a.valueForKey(name));
    name.release();
    return result;
  }

  List<GLMapValue> valuesForKey(String key) {
    if (!_android) {
      final values = _i.valuesForKey(key.toNSString());
      return [
        if (values != null)
          for (var n = 0; n < values.count; n++)
            GLMapValue._fromI(i.GLMapValue.as(values.objectAtIndex(n)))!,
      ];
    }
    final name = key.toJString();
    final values = _a.valuesForKey(name);
    name.release();
    if (values == null) return const [];
    final result = [
      for (var n = 0; n < values.length; n++) GLMapValue._fromA(values[n])!,
    ];
    values.release();
    return result;
  }

  /// Sets a tag; a null [value] removes it.
  void setValueForKey(String key, String? value) {
    if (!_android) {
      _i.setValue(value?.toNSString(), forKey: key.toNSString());
      return;
    }
    final name = key.toJString(), text = value?.toJString();
    _a.setValueForKey(name, text);
    name.release();
    text?.release();
  }

  GLMapValue? localizedName(GLMapLocaleSettings localeSettings) => _android
      ? GLMapValue._fromA(
          _a.localizedName(localeSettings._n as a.GLMapLocaleSettings),
        )
      : GLMapValue._fromI(
          _i.localizedName(localeSettings._n as i.GLMapLocaleSettings),
        );

  /// Replaces the tags of this object with the tags [other] has now.
  void copyProperties(GLMapVectorObject other) =>
      _android ? _a.copyProperties(other._a) : _i.copyProperties(other._i);

  int get pointCount => _android ? _a.pointCount : _i.pointCount;
  int get lineCount => _android ? _a.lineCount : _i.lineCount;
  int get polygonCount => _android ? _a.polygonCount : _i.polygonCount;

  /// First point and point count of a line.
  ({int start, int count}) rangeOfPointsForLine(int lineIndex) {
    RangeError.checkValidIndex(lineIndex, null, 'lineIndex', lineCount);
    if (_android) {
      return (
        start: _a.getLinePointStart(lineIndex),
        count: _a.getLinePointCount(lineIndex),
      );
    }
    final range = _i.rangeOfPointsForLineAtIndex(lineIndex);
    return (start: range.location, count: range.length);
  }

  /// First line and line count of a polygon.
  ({int start, int count}) rangeOfLinesForPolygon(int polygonIndex) {
    RangeError.checkValidIndex(
      polygonIndex,
      null,
      'polygonIndex',
      polygonCount,
    );
    if (_android) {
      return (
        start: _a.getPolygonLineStart(polygonIndex),
        count: _a.getPolygonLineCount(polygonIndex),
      );
    }
    final range = _i.rangeOfLinesForPolygonAtIndex(polygonIndex);
    return (start: range.location, count: range.length);
  }

  /// Points [start, start + count) as packed x, y pairs in internal map units.
  Float64List points([int start = 0, int? count]) {
    final total = pointCount;
    count ??= total - start;
    RangeError.checkValidRange(start, start + count, total);
    final result = Float64List(count * 2);
    if (_android) {
      final values = a.GLMapCoreNative.points(_a, start, count)!;
      result.setAll(0, values.getRange(0, count * 2));
      values.release();
    } else {
      final object = _i;
      for (var n = 0; n < count; n++) {
        final point = object.pointAtIndex(start + n);
        result[n * 2] = point.x;
        result[n * 2 + 1] = point.y;
      }
    }
    return result;
  }
}

/// A list of vector objects.
class GLMapVectorObjectList extends _Native {
  GLMapVectorObjectList()
    : super(
        _android
            ? a.GLMapVectorObjectList()
            : i.GLMapVectorObjectArray.alloc().init(),
      );
  GLMapVectorObjectList._(super.native);

  a.GLMapVectorObjectList get _a => _n as a.GLMapVectorObjectList;
  i.GLMapVectorObjectArray get _i => _n as i.GLMapVectorObjectArray;

  int get length => _android ? _a.size() : _i.count;

  GLMapVectorObject operator [](int index) {
    RangeError.checkValidIndex(index, this, null, length);
    return GLMapVectorObject._(
      _android ? _a.get(index) : _i.objectAtIndex(index),
    );
  }

  GLMapBBox get bbox => _android ? _bboxA(_a.bBox) : _bboxI(_i.bbox);

  void add(GLMapVectorObject object) => insert(length, object);

  void insert(int index, GLMapVectorObject object) {
    RangeError.checkValueInInterval(index, 0, length, 'index');
    if (_android) {
      _a.insertObject(index, object._a);
    } else {
      _i.insertObject(object._i, atIndex: index);
    }
  }

  void removeAt(int index) {
    RangeError.checkValidIndex(index, this, null, length);
    _android ? _a.remove(index) : _i.removeObjectAtIndex(index);
  }

  /// Inserts a point object at [index], or appends it.
  void addPoint(GLMapGeoPoint point, {int? index}) {
    final at = index ?? length;
    RangeError.checkValueInInterval(at, 0, length, 'index');
    if (_android) {
      _a.addPoint(at, point.lat, point.lon);
    } else {
      final object = GLMapVectorObject.createGeoPoint(point);
      _i.insertObject(object._i, atIndex: at);
      object.dispose();
    }
  }

  /// Sets a tag of the object at [index]; a null [value] removes it.
  void setObjectTag(int index, String key, String? value) {
    RangeError.checkValidIndex(index, this, null, length);
    if (_android) {
      final name = key.toJString(), text = value?.toJString();
      _a.setObjectTag(index, name, text);
      name.release();
      text?.release();
    } else {
      _i
          .objectAtIndex(index)
          .setValue(value?.toNSString(), forKey: key.toNSString());
    }
  }
}

/// Builds lines and polygons point by point.
class GeometryBuilder extends _Native {
  GeometryBuilder()
    : super(_android ? a.GeometryBuilder() : i.GeometryBuilder.alloc().init());

  a.GeometryBuilder get _a => _n as a.GeometryBuilder;
  i.GeometryBuilder get _i => _n as i.GeometryBuilder;

  /// Starts a polygon; the lines added next are its rings.
  void beginPolygon() => _android ? _a.beginPolygon() : _i.beginPolygon();

  /// Starts a line; the points added next belong to it.
  void beginLine() => _android ? _a.beginLine() : _i.beginLine();

  void addPoint(GLMapPoint point) {
    if (_android) {
      final value = _aPoint(point);
      _a.addPoint(value);
      value.release();
    } else {
      _i.addPoint(_iPoint(point));
    }
  }

  void addGeoPoint(GLMapGeoPoint point) => _android
      ? _a.addPointLatLon(point.lat, point.lon)
      : _i.addGeoPoint(_iGeo(point));

  void addLine(List<GLMapPoint> points) => addPackedLine(
    Float64List.fromList([
      for (final point in points) ...[point.x, point.y],
    ]),
  );

  void addGeoLine(List<GLMapGeoPoint> points) => addPackedGeoLine(
    Float64List.fromList([
      for (final point in points) ...[point.lat, point.lon],
    ]),
  );

  /// Adds a line from packed x, y pairs in internal map units.
  void addPackedLine(Float64List xy) {
    _checkPairs(xy);
    if (_android) {
      final values = _aDoubles(xy);
      a.GLMapCoreNative.addLine(_a, values);
      values.release();
    } else {
      _withDoubles(
        xy,
        (data) => _i.addLine$1(data.cast(), count: xy.length ~/ 2),
      );
    }
  }

  /// Adds a line from packed latitude, longitude pairs in degrees.
  void addPackedGeoLine(Float64List latLon) {
    _checkPairs(latLon);
    if (_android) {
      final swapped = Float64List(latLon.length);
      for (var n = 0; n < latLon.length; n += 2) {
        swapped[n] = latLon[n + 1];
        swapped[n + 1] = latLon[n];
      }
      final values = _aDoubles(swapped);
      _a.addLineLonLat(values);
      values.release();
    } else {
      _withDoubles(
        latLon,
        (data) => _i.addGeoLine(data.cast(), count: latLon.length ~/ 2),
      );
    }
  }

  /// Returns the built object, or null when nothing valid was added.
  GLMapVectorObject? build() {
    final Object? result = _android ? _a.build() : _i.build();
    return result == null ? null : GLMapVectorObject._(result);
  }

  void clear() => _android ? _a.clear() : _i.clear();
}

void _checkPairs(Float64List values) {
  if (values.length.isOdd) {
    throw const GLMapException(
      GLMapErrorKind.invalidArgument,
      'Packed coordinates need an even length',
    );
  }
}

jni.JDoubleArray _aDoubles(Float64List values) =>
    jni.JDoubleArray(values.length)..setRange(0, values.length, values);

void _withDoubles(
  Float64List values,
  void Function(ffi.Pointer<ffi.Double>) call,
) {
  final data = malloc<ffi.Double>(values.length);
  try {
    data.asTypedList(values.length).setAll(0, values);
    call(data);
  } finally {
    malloc.free(data);
  }
}
