part of 'core.dart';

/// A snapshot of the map camera; the argument of hit tests. Owns native memory.
class GLMapViewState extends _Native {
  GLMapViewState._(super.native);

  a.GLMapViewState get _a => _n as a.GLMapViewState;
  i.GLMapViewState get _i => _n as i.GLMapViewState;

  GLMapPoint get center =>
      _android ? _pointA(_a.getCenter(a.MapPoint())) : _pointI(_i.center);

  GLMapGeoPoint get geoCenter =>
      _android ? _geoA(_a.getGeoCenter(a.MapGeoPoint())) : _geoI(_i.geoCenter);

  double get zoom => _android ? _a.zoom : _i.zoom;
  double get scale => _android ? _a.scale : _i.scale;

  /// Rotation in degrees.
  double get angle => _android ? _a.angle : _i.angle;

  /// Pitch in degrees.
  double get pitch => _android ? _a.pitch : _i.pitch;

  /// The point of the view, in relative coordinates, that shows the map center.
  ui.Offset get origin {
    if (_android) {
      final point = _a.getOrigin(a.PointF());
      final result = ui.Offset(point.x, point.y);
      point.release();
      return result;
    }
    final point = _i.origin;
    return ui.Offset(point.x, point.y);
  }

  /// Converts a point of the view, in logical pixels, to internal map units.
  GLMapPoint makeMapPointFromDisplayPoint(ui.Offset point) => _android
      ? _pointA(
          _a.convertDisplayToInternal(
            point.dx * _screenScale,
            point.dy * _screenScale,
            a.MapPoint(),
          ),
        )
      : _pointI(_i.makeMapPointFromDisplayPoint(_iOffset(point)));

  /// Converts internal map units to a point of the view in logical pixels.
  ui.Offset makeDisplayPointFromMapPoint(
    GLMapPoint point, {
    double elevation = 0,
  }) {
    if (_android) {
      final source = _aPoint(point);
      final result = _a.convertInternalToDisplay(source, elevation, a.PointF());
      final offset = ui.Offset(
        result.x / _screenScale,
        result.y / _screenScale,
      );
      source.release();
      result.release();
      return offset;
    }
    final result = _i.makeDisplayPointFromMapPoint(
      _iPoint(point),
      elevation: elevation,
    );
    return ui.Offset(result.x, result.y);
  }

  /// The point of [object] nearest to [point] within [maxDistance] logical pixels, or null.
  GLMapPoint? findNearestPointNearObject(
    GLMapPoint point,
    GLMapVectorObject object,
    double maxDistance,
  ) {
    if (_android) {
      final source = _aPoint(point);
      final result = _a.findNearestPoint$1(source, object._a, maxDistance);
      source.release();
      return result == null ? null : _pointA(result);
    }
    return _nearest(
      point,
      (out) => _i.findNearestPoint(
        out,
        nearObject: object._i,
        maxDistance: maxDistance,
      ),
    );
  }

  /// The point of [track] nearest to [point] within [maxDistance] logical pixels, or null.
  GLMapPoint? findNearestPointNearTrack(
    GLMapPoint point,
    GLMapTrackData track,
    double maxDistance,
  ) {
    if (_android) {
      final source = _aPoint(point);
      final result = _a.findNearestPoint(source, track._a, maxDistance);
      source.release();
      return result == null ? null : _pointA(result);
    }
    return _nearest(
      point,
      (out) => _i.findNearestPoint$1(
        out,
        nearTrack: track._i,
        maxDistance: maxDistance,
      ),
    );
  }

  static GLMapPoint? _nearest(
    GLMapPoint point,
    bool Function(ffi.Pointer<i.GLMapPoint>) find,
  ) {
    final out = calloc<i.GLMapPoint>();
    try {
      out.ref
        ..x = point.x
        ..y = point.y;
      return find(out) ? GLMapPoint(out.ref.x, out.ref.y) : null;
    } finally {
      calloc.free(out);
    }
  }
}

objc.CGPoint _iOffset(ui.Offset point) => ffi.Struct.create<objc.CGPoint>()
  ..x = point.dx
  ..y = point.dy;
