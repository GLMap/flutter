part of 'core.dart';

/// Points of a track with a colour per point.
class GLMapTrackData extends _Native {
  GLMapTrackData._(super.native, {super.owned});

  /// A track from packed x, y pairs in internal map units, coloured by [colors] (ARGB per pair) or [color].
  /// A NaN, NaN pair starts a new segment.
  factory GLMapTrackData.fromPoints(
    Float64List xy, {
    Uint32List? colors,
    ui.Color color = const ui.Color(0xFF000000),
  }) => GLMapTrackData._create(xy, colors, color, false);

  /// A track from packed latitude, longitude pairs in degrees, coloured by [colors] (ARGB per pair) or [color].
  /// A NaN, NaN pair starts a new segment.
  factory GLMapTrackData.fromGeoPoints(
    Float64List latLon, {
    Uint32List? colors,
    ui.Color color = const ui.Color(0xFF000000),
  }) => GLMapTrackData._create(latLon, colors, color, true);

  factory GLMapTrackData._create(
    Float64List pairs,
    Uint32List? colors,
    ui.Color color,
    bool geo,
  ) {
    _checkPairs(pairs);
    final count = pairs.length ~/ 2;
    if (colors != null && colors.length != count) {
      throw const GLMapException(
        GLMapErrorKind.invalidArgument,
        'Track needs one colour per point',
      );
    }
    if (_android) {
      final values = _aDoubles(pairs);
      final argb = colors == null
          ? (jni.JIntArray(1)..[0] = _aColor(color))
          : (jni.JIntArray(count)..setRange(
              0,
              count,
              colors.buffer.asInt32List(colors.offsetInBytes, count),
            ));
      final data = a.GLMapCoreNative.trackData(values, argb, geo);
      values.release();
      argb.release();
      return GLMapTrackData._(data ?? (throw _invalidTrack));
    }
    final points = calloc<i.GLTrackPoint>(count);
    try {
      final single = _abgr(color.toARGB32());
      for (var n = 0; n < count; n++) {
        final point = points + n;
        final first = pairs[n * 2], second = pairs[n * 2 + 1];
        // A point that is not finite starts a new segment.
        if (geo && first.isFinite && second.isFinite) {
          point.ref.pt = i.GLMapPointMakeFromGeoCoordinates(first, second);
        } else {
          point.ref.pt
            ..x = first
            ..y = second;
        }
        point.ref.color.color = colors == null ? single : _abgr(colors[n]);
      }
      final data = i.GLMapTrackData.alloc().initWithPoints(
        points,
        count: count,
      );
      return GLMapTrackData._(data ?? (throw _invalidTrack));
    } finally {
      calloc.free(points);
    }
  }

  static const _invalidTrack = GLMapException(
    GLMapErrorKind.invalidArgument,
    'Invalid track points',
  );

  a.GLMapTrackData get _a => _n as a.GLMapTrackData;
  i.GLMapTrackData get _i => _n as i.GLMapTrackData;

  GLMapBBox get bbox => _android ? _bboxA(_a.bBox) : _bboxI(_i.bbox());

  /// Length in internal map units.
  double get length => _android ? _a.calculateLength() : _i.calculateLength();

  /// The point at [distance] metres from the start.
  GLMapPoint pointAtLineDistance(double distance) => _android
      ? _pointA(_a.pointAtLineDistance(distance))
      : _pointI(_i.pointAtLineDistance(distance));

  /// Samples the track at [locations], ascending distances from its start in internal map units.
  /// Returns x, y, dx, dy per sample: the position in internal map units and the direction as a unit vector.
  /// A location at or past the end of the track gives no sample.
  Float64List sample(Float64List locations) {
    if (_android) {
      final values = _aDoubles(locations);
      final samples = _a.sample(values);
      values.release();
      final result = samples.getRange(0, samples.length);
      samples.release();
      return result;
    }
    final count = locations.length;
    final data = malloc<ffi.Double>(count * 5);
    try {
      data.asTypedList(count).setAll(0, locations);
      final result = data + count;
      final written = _i.sample(data, count: count, result: result.cast());
      return Float64List.fromList(result.asTypedList(written * 4));
    } finally {
      malloc.free(data);
    }
  }

  /// Returns a copy with one more point.
  GLMapTrackData copyAndAddPoint(
    GLMapPoint point,
    ui.Color color, {
    bool startNewSegment = false,
  }) {
    if (_android) {
      return GLMapTrackData._(
        _a.copyTrackAndAddPoint(
          point.x,
          point.y,
          _aColor(color),
          startNewSegment,
        ),
      );
    }
    final value = ffi.Struct.create<i.GLTrackPoint>()
      ..pt = _iPoint(point)
      ..color.color = _abgr(color.toARGB32());
    return GLMapTrackData._(
      _i.trackDataByAppendingPoint(
            value,
            startingNewSegment: startNewSegment,
          ) ??
          (throw _invalidTrack),
    );
  }
}
