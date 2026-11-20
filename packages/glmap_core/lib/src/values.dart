part of 'core.dart';

/// A point in internal map units.
@immutable
class GLMapPoint {
  const GLMapPoint(this.x, this.y);

  factory GLMapPoint.fromGeoPoint(GLMapGeoPoint point) {
    if (_android) {
      return _pointA(
        a.MapPoint.CreateFromGeoCoordinates(point.lat, point.lon)!,
      );
    }
    return _pointI(i.GLMapPointMakeFromGeoCoordinates(point.lat, point.lon));
  }

  static const zero = GLMapPoint(0, 0);

  /// Size of the world in internal map units.
  static const double max = 1073741824;

  final double x, y;

  GLMapGeoPoint toGeoPoint() => GLMapGeoPoint.fromMapPoint(this);

  @override
  bool operator ==(Object other) =>
      other is GLMapPoint && other.x == x && other.y == y;
  @override
  int get hashCode => Object.hash(x, y);
  @override
  String toString() => 'GLMapPoint($x, $y)';
}

/// A geographic point in degrees.
@immutable
class GLMapGeoPoint {
  const GLMapGeoPoint(this.lat, this.lon);

  factory GLMapGeoPoint.fromMapPoint(GLMapPoint point) {
    if (_android) {
      final source = _aPoint(point);
      final geo = a.MapGeoPoint.new$2(source);
      source.release();
      return _geoA(geo);
    }
    return _geoI(i.GLMapGeoPointFromMapPoint(_iPoint(point)));
  }

  final double lat, lon;

  GLMapPoint toMapPoint() => GLMapPoint.fromGeoPoint(this);

  /// Great-circle distance in metres.
  double distance(GLMapGeoPoint other) {
    if (_android) {
      final from = _aGeo(this);
      final result = from.distance(other.lat, other.lon);
      from.release();
      return result;
    }
    return i.GLMapDistanceBetweenGeoPoints(_iGeo(this), _iGeo(other));
  }

  /// Bearing to [other] in degrees clockwise from north.
  double bearingAngle(GLMapGeoPoint other) {
    if (_android) {
      final from = _aGeo(this);
      final result = from.bearingAngle(other.lat, other.lon);
      from.release();
      return result;
    }
    return i.GLMapBearingBetweenGeoPoints(_iGeo(this), _iGeo(other));
  }

  @override
  bool operator ==(Object other) =>
      other is GLMapGeoPoint && other.lat == lat && other.lon == lon;
  @override
  int get hashCode => Object.hash(lat, lon);
  @override
  String toString() => 'GLMapGeoPoint($lat, $lon)';
}

/// An axis-aligned box in internal map units. A negative size means empty.
@immutable
class GLMapBBox {
  const GLMapBBox(this.origin, this.size);

  /// The smallest box that holds [points].
  factory GLMapBBox.fromPoints(Iterable<GLMapPoint> points) =>
      points.fold(empty, (box, point) => box.addPoint(point));

  static const empty = GLMapBBox(GLMapPoint.zero, GLMapPoint(-1, -1));

  final GLMapPoint origin, size;

  bool get isEmpty => size.x < 0 || size.y < 0;

  GLMapPoint get center =>
      GLMapPoint(origin.x + size.x / 2, origin.y + size.y / 2);

  /// Returns this box grown to hold [point].
  GLMapBBox addPoint(GLMapPoint point) {
    if (size.x < 0 && size.y < 0) return GLMapBBox(point, GLMapPoint.zero);
    var ox = origin.x, oy = origin.y, sx = size.x, sy = size.y;
    if (point.x < ox) {
      sx += ox - point.x;
      ox = point.x;
    }
    if (point.x > ox + sx) sx = point.x - ox;
    if (point.y < oy) {
      sy += oy - point.y;
      oy = point.y;
    }
    if (point.y > oy + sy) sy = point.y - oy;
    return GLMapBBox(GLMapPoint(ox, oy), GLMapPoint(sx, sy));
  }

  bool intersects(GLMapBBox other) =>
      origin.x <= other.origin.x + other.size.x &&
      other.origin.x <= origin.x + size.x &&
      origin.y <= other.origin.y + other.size.y &&
      other.origin.y <= origin.y + size.y;

  /// Whether [point] is inside, also when the box crosses the antimeridian.
  bool contains(GLMapPoint point) {
    if (point.y < origin.y || point.y > origin.y + size.y) return false;
    for (final shift in const [0.0, -GLMapPoint.max, GLMapPoint.max]) {
      if (point.x >= origin.x + shift && point.x <= origin.x + size.x + shift) {
        return true;
      }
    }
    return false;
  }

  @override
  bool operator ==(Object other) =>
      other is GLMapBBox && other.origin == origin && other.size == size;
  @override
  int get hashCode => Object.hash(origin, size);
  @override
  String toString() => 'GLMapBBox($origin, $size)';
}

GLMapPoint _pointA(a.MapPoint point) {
  final result = GLMapPoint(point.x, point.y);
  point.release();
  return result;
}

GLMapGeoPoint _geoA(a.MapGeoPoint point) {
  final result = GLMapGeoPoint(point.lat, point.lon);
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

a.MapPoint _aPoint(GLMapPoint point) => a.MapPoint.new$1(point.x, point.y);
a.MapGeoPoint _aGeo(GLMapGeoPoint point) =>
    a.MapGeoPoint.new$1(point.lat, point.lon);
a.GLMapBBox _aBBox(GLMapBBox box) =>
    a.GLMapBBox.new$1(box.origin.x, box.origin.y, box.size.x, box.size.y);

GLMapPoint _pointI(i.GLMapPoint point) => GLMapPoint(point.x, point.y);
GLMapGeoPoint _geoI(i.GLMapGeoPoint point) =>
    GLMapGeoPoint(point.lat, point.lon);
GLMapBBox _bboxI(i.GLMapBBox box) => GLMapBBox(
  GLMapPoint(box.origin.x, box.origin.y),
  GLMapPoint(box.size.x, box.size.y),
);

i.GLMapPoint _iPoint(GLMapPoint point) => ffi.Struct.create<i.GLMapPoint>()
  ..x = point.x
  ..y = point.y;
i.GLMapGeoPoint _iGeo(GLMapGeoPoint point) =>
    ffi.Struct.create<i.GLMapGeoPoint>()
      ..lat = point.lat
      ..lon = point.lon;
i.GLMapBBox _iBBox(GLMapBBox box) => ffi.Struct.create<i.GLMapBBox>()
  ..origin = _iPoint(box.origin)
  ..size = _iPoint(box.size);

/// ARGB as the 32-bit signed integer Java uses for colours.
int _aColor(ui.Color color) => color.toARGB32().toSigned(32);

/// ARGB as the ABGR-packed GLMapColor value.
int _abgr(int argb) =>
    (argb & 0xFF00FF00) | ((argb & 0xFF) << 16) | ((argb >> 16) & 0xFF);
