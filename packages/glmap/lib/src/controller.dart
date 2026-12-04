part of 'map.dart';

/// A tap or a long press on the map.
@immutable
class GLMapGestureEvent {
  const GLMapGestureEvent(this.point, this.geoPoint);

  /// Position in the map view, in logical pixels.
  final Offset point;
  final GLMapGeoPoint geoPoint;
}

/// The map of a [GLMap] widget. Removing the widget disposes it: later calls throw.
///
/// All members must be used from the main isolate.
class GLMapController {
  GLMapController._(this.viewId, this.nativeId) {
    if (_android) {
      final view = a.GLMapNative.mapView(nativeId);
      _view = view;
      _renderer = view?.renderer;
    } else {
      _view = i.GLMapFlutterNative.mapViewForId(nativeId);
    }
    if (_view == null) throw _disposedError;
    _attachGestures();
  }

  /// The platform view id of the widget.
  final int viewId;

  /// Identifies this map in the whole process; native code finds the native map view by it.
  final int nativeId;
  Object? _view;
  a.GLMapViewRenderer? _renderer;
  bool _disposed = false;

  final _objects = <GLMapDrawObject>{};
  final _animations = <GLMapAnimation>{};
  final _pending = <Completer<Object?>>{};
  GLMapLocaleSettings? _localeSettings;
  GLMapTileSource? _base;
  List<GLMapTileSource> _overlays = const [];

  a.GLMapViewRenderer get _r => _disposed ? throw _disposedError : _renderer!;
  a.GLMapFlutterView get _av =>
      _disposed ? throw _disposedError : _view! as a.GLMapFlutterView;
  i.GLMapFlutterView get _v =>
      _disposed ? throw _disposedError : _view! as i.GLMapFlutterView;

  static const _disposedError = GLMapException(
    GLMapErrorKind.disposed,
    'The GLMap widget has been removed',
  );

  // Camera.

  /// The map point shown at [mapOrigin]. While animating, the target value.
  GLMapPoint get mapCenter =>
      _android ? _pointA(_r.mapCenter) : _pointI(_v.mapCenter);
  set mapCenter(GLMapPoint value) => _android
      ? _r.setMapCenterXY(value.x, value.y)
      : _v.mapCenter = _iPoint(value);

  GLMapGeoPoint get mapGeoCenter {
    if (!_android) {
      final point = _v.mapGeoCenter;
      return GLMapGeoPoint(point.lat, point.lon);
    }
    final point = _r.mapGeoCenter;
    final result = GLMapGeoPoint(point.lat, point.lon);
    point.release();
    return result;
  }

  set mapGeoCenter(GLMapGeoPoint value) => _android
      ? _r.setMapGeoCenterLatLon(value.lat, value.lon)
      : _v.mapGeoCenter = _iGeo(value);

  double get mapZoom => _android ? _r.mapZoom : _v.mapZoomLevel;
  set mapZoom(double value) =>
      _android ? _r.mapZoom = value : _v.mapZoomLevel = value;

  /// The scale, 2 to the power of [mapZoom].
  double get mapScale => _android ? _r.mapScale : _v.mapScale;
  set mapScale(double value) =>
      _android ? _r.mapScale = value : _v.mapScale = value;

  /// Rotation in degrees.
  double get mapAngle => _android ? _r.mapAngle : _v.mapAngle;
  set mapAngle(double value) =>
      _android ? _r.mapAngle = value : _v.mapAngle = value;

  /// Pitch in degrees.
  double get mapPitch => _android ? _r.mapPitch : _v.mapPitch;
  set mapPitch(double value) =>
      _android ? _r.mapPitch = value : _v.mapPitch = value;

  /// The point of the view, in relative coordinates from 0 to 1, that shows [mapCenter].
  Offset get mapOrigin {
    if (!_android) {
      final point = _v.mapOrigin;
      return Offset(point.x, point.y);
    }
    final point = _pointA(_r.mapOrigin);
    return Offset(point.x, point.y);
  }

  set mapOrigin(Offset value) => _android
      ? _r.setMapOrigin(value.dx, value.dy)
      : _v.mapOrigin = _iOffset(value);

  /// The largest [mapScale] the map goes to, 2 to the power of the zoom.
  double get maxScale => _android ? _r.maxScale : _v.maxScale;
  set maxScale(double value) =>
      _android ? _r.maxScale = value : _v.maxScale = value;

  /// The visible part of the map.
  GLMapBBox get bbox => _android ? _bboxA(_r.bBox) : _bboxI(_v.bbox);

  /// The zoom at which [bbox] fits the visible map area, or [viewSize] in logical pixels.
  double mapZoomForBBox(GLMapBBox bbox, {Size? viewSize}) {
    if (_android) {
      final box = _aBBox(bbox);
      final zoom = viewSize == null
          ? _r.mapZoomForBBox$1(box)
          : _r.mapZoomForBBox(
              box,
              (viewSize.width * _s).round(),
              (viewSize.height * _s).round(),
            );
      box.release();
      return zoom;
    }
    final scale = viewSize == null
        ? _v.mapScaleForBBox(_iBBox(bbox))
        : _v.mapScaleForBBox$1(
            _iBBox(bbox),
            viewSize: ffi.Struct.create<objc.CGSize>()
              ..width = viewSize.width
              ..height = viewSize.height,
          );
    return scale == 0 ? 0 : math.log(scale) / math.ln2;
  }

  // Conversions; display points are in logical pixels of the map view.

  GLMapPoint makeMapPointFromDisplayPoint(Offset point) => _android
      ? _pointA(_r.convertDisplayToInternal(point.dx * _s, point.dy * _s))
      : _pointI(_v.makeMapPointFromDisplayPoint(_iOffset(point)));

  Offset makeDisplayPointFromMapPoint(GLMapPoint point) {
    if (!_android) {
      final result = _v.makeDisplayPointFromMapPoint(_iPoint(point));
      return Offset(result.x, result.y);
    }
    final source = _aPoint(point);
    final result = _r.convertInternalToDisplay$1(source);
    final offset = Offset(result.x / _s, result.y / _s);
    source.release();
    result.release();
    return offset;
  }

  Offset makeDisplayPointFromGeoPoint(GLMapGeoPoint point) =>
      makeDisplayPointFromMapPoint(GLMapPoint.fromGeoPoint(point));

  GLMapGeoPoint makeGeoPointFromDisplayPoint(Offset point) =>
      makeMapPointFromDisplayPoint(point).toGeoPoint();

  /// Converts metres at the map center to internal map units.
  double makeInternalFromMeters(double meters) => _android
      ? _r.convertMetersToInternal(meters)
      : _v.makeInternalFromMeters(meters);

  // State snapshots.

  /// The camera of the last rendered frame, or null before the first frame. Dispose it after use.
  GLMapViewState? get state {
    final Object? native = _android ? _r.state : _v.visibleState;
    return native == null ? null : GLMapCoreInterop.viewState(native);
  }

  /// The camera of the next rendered frame. Dispose it after use.
  Future<GLMapViewState> captureState() {
    final result = Completer<GLMapViewState>();
    void complete(Object? native) {
      if (native == null) return;
      if (result.isCompleted) {
        GLMapCoreInterop.release(native);
      } else {
        result.complete(GLMapCoreInterop.viewState(native));
      }
    }

    if (_android) {
      final callback = a.GLMapNative$ObjectCallback.implement(
        a.$GLMapNative$ObjectCallback(call: complete, call$async: true),
      );
      a.GLMapNative.captureState(_r, callback);
      callback.release();
    } else {
      _v.captureState(i.ObjCBlock_ffiVoid_GLMapViewState.listener(complete));
    }
    return _track(result);
  }

  // Animation.

  /// Runs [block] synchronously; camera and drawable values it sets are animated.
  GLMapAnimation animate(void Function(GLMapAnimation animation) block) {
    if (GLMapAnimation._current != null) {
      throw const GLMapException(
        GLMapErrorKind.invalidArgument,
        'animate cannot be called inside an animate block',
      );
    }
    final animation = GLMapAnimation._(this);
    Object? error;
    StackTrace? stack;
    void run(Object native) {
      final outer = GLMapAnimation._current;
      animation._native = native;
      GLMapAnimation._current = animation;
      try {
        block(animation);
      } catch (caught, trace) {
        error = caught;
        stack = trace;
      } finally {
        GLMapAnimation._current = outer;
      }
    }

    _animations.add(animation);
    if (_android) {
      final callback = a.GLMapViewRenderer$AnimateCallback.implement(
        a.$GLMapViewRenderer$AnimateCallback(
          run: (native) {
            final completion = a.GLMapNative$BoolCallback.implement(
              a.$GLMapNative$BoolCallback(
                call: animation._finish,
                call$async: true,
              ),
            );
            a.GLMapNative.setCompletion(native, completion);
            completion.release();
            run(native);
          },
        ),
      );
      _r.animate(callback).release();
      callback.release();
    } else {
      _v.animate$1(
        i.ObjCBlock_ffiVoid_GLMapAnimation.fromFunction(run),
        withCompletion: i.ObjCBlock_ffiVoid_bool.listener(animation._finish),
      );
    }
    if (error != null) Error.throwWithStackTrace(error!, stack!);
    return animation;
  }

  void cancelMapAnimations() =>
      _android ? _r.cancelMapAnimations() : _v.cancelMapAnimations();

  // Objects.

  /// Draws [object] on this map.
  void add(GLMapDrawObject object) {
    final native = object._n;
    final other = object._map;
    if (identical(other, this)) return;
    if (other != null && !other._disposed) other.remove(object);
    _android
        ? _r.add(native as a.GLMapDrawObject)
        : _v.add(native as i.GLMapDrawObject);
    object._map = this;
    _objects.add(object);
  }

  void remove(GLMapDrawObject object) {
    if (!identical(object._map, this)) return;
    final native = object._n;
    _android
        ? _r.remove(native as a.GLMapDrawObject)
        : _v.remove(native as i.GLMapDrawObject);
    object._map = null;
    _objects.remove(object);
  }

  void removeAllObjects() => _objects.toList().forEach(remove);

  // Appearance.

  void setStyle(GLMapVectorCascadeStyle style) =>
      _android ? _r.style = _aCascade(style) : _v.setStyle(_iCascade(style));

  /// The locale settings set through this controller; null means the SDK default.
  GLMapLocaleSettings? get localeSettings => _localeSettings;
  set localeSettings(GLMapLocaleSettings? value) {
    if (value == null) return;
    final native = GLMapCoreInterop.handle(value);
    _android
        ? _r.localeSettings = native as a.GLMapLocaleSettings
        : _v.localeSettings = native as i.GLMapLocaleSettings;
    _localeSettings = value;
  }

  double get fontScale => _android ? _r.fontScale : _v.fontScale;
  set fontScale(double value) =>
      _android ? _r.fontScale = value : _v.fontScale = value;

  /// Reloads the tiles, for example after a style, locale or tile source change.
  void reloadTiles() => _android ? _r.reloadTiles() : _v.reloadTiles();

  bool get drawHillshades => _android ? _r.drawHillshades : _v.drawHillshades;
  set drawHillshades(bool value) =>
      _android ? _r.drawHillshades = value : _v.drawHillshades = value;

  bool get drawElevationLines =>
      _android ? _r.drawElevationLines : _v.drawElevationLines;
  set drawElevationLines(bool value) =>
      _android ? _r.drawElevationLines = value : _v.drawElevationLines = value;

  bool get drawSlopes => _android ? _r.drawSlopes : _v.drawSlopes;
  set drawSlopes(bool value) =>
      _android ? _r.drawSlopes = value : _v.drawSlopes = value;

  /// Vertical exaggeration of the terrain; 0 draws a flat map.
  double get altitudeScale => _android ? _r.altitudeScale : _v.altitudeScale;
  set altitudeScale(double value) =>
      _android ? _r.altitudeScale = value : _v.altitudeScale = value;

  /// The part of the view covered by other widgets, in logical pixels; Android keeps whole pixels.
  EdgeInsets get visibleMapInsets {
    if (!_android) {
      final insets = _v.visibleInsets;
      return EdgeInsets.fromLTRB(
        insets.left,
        insets.top,
        insets.right,
        insets.bottom,
      );
    }
    final insets = _r.visibleMapInsets;
    final result = EdgeInsets.fromLTRB(
      insets.left / _s,
      insets.top / _s,
      insets.right / _s,
      insets.bottom / _s,
    );
    insets.release();
    return result;
  }

  set visibleMapInsets(EdgeInsets value) => _android
      ? _r.setVisibleMapInsets(
          (value.left * _s).round(),
          (value.top * _s).round(),
          (value.right * _s).round(),
          (value.bottom * _s).round(),
        )
      : _v.visibleInsets = _iInsets(value);

  GLMapPlacement get attributionPosition =>
      GLMapPlacement.values[_android
          ? _r.attributionPosition
          : _v.attributionPosition.value];
  set attributionPosition(GLMapPlacement value) => _android
      ? _r.attributionPosition = value.index
      : _v.attributionPosition = i.GLMapPlacement.fromValue(value.index);

  /// Draws the map only inside [bbox] and between the two zoom levels.
  void enableClipping(
    GLMapBBox bbox, {
    required double minLevel,
    required double maxLevel,
  }) {
    if (_android) {
      final box = _aBBox(bbox);
      _r.enableClipping(box, minLevel, maxLevel);
      box.release();
    } else {
      _v.enableClipping(_iBBox(bbox), minLevel: minLevel, maxLevel: maxLevel);
    }
  }

  void disableClipping() =>
      _android ? _r.disableClipping() : _v.disableClipping();

  // Tile sources.

  /// The base tile source; GLMap vector tiles by default.
  GLMapTileSource get base {
    final current = _base;
    if (current != null) return current;
    final Object? native = _android ? _r.base : _v.base;
    return _base = native == null
        ? GLMapVectorTileSource()
        : GLMapVectorTileSource._(native);
  }

  set base(GLMapTileSource value) {
    _android
        ? _r.base = value._n as a.GLMapTileSource
        : _v.base = value._n as i.GLMapTileSource;
    _base = value;
  }

  /// Tile sources drawn above [base], in order.
  List<GLMapTileSource> get overlays => _overlays;
  set overlays(List<GLMapTileSource> value) {
    if (_android) {
      final sources = jni.JArray.of(a.GLMapTileSource.type, [
        for (final source in value) source._n as a.GLMapTileSource,
      ]);
      _r.overlays = sources;
      sources.release();
    } else {
      final sources = objc.NSMutableArray();
      for (final source in value) {
        sources.addObject(source._n as objc.ObjCObject);
      }
      _v.overlays = sources;
    }
    _overlays = List.unmodifiable(value);
  }

  // Gestures.

  bool get isScrollEnabled =>
      _android ? _r.isScrollEnabled : _v.isScrollEnabled;
  set isScrollEnabled(bool value) =>
      _android ? _r.scrollEnabled = value : _v.isScrollEnabled = value;

  bool get isZoomEnabled => _android ? _r.isZoomEnabled : _v.isZoomEnabled;
  set isZoomEnabled(bool value) =>
      _android ? _r.zoomEnabled = value : _v.isZoomEnabled = value;

  bool get isRotateEnabled =>
      _android ? _r.isRotateEnabled : _v.isRotateEnabled;
  set isRotateEnabled(bool value) =>
      _android ? _r.rotateEnabled = value : _v.isRotateEnabled = value;

  bool get isPitchEnabled => _android ? _r.isPitchEnabled : _v.isPitchEnabled;
  set isPitchEnabled(bool value) =>
      _android ? _r.pitchEnabled = value : _v.isPitchEnabled = value;

  // Events.

  final _taps = StreamController<GLMapGestureEvent>.broadcast();
  final _longPresses = StreamController<GLMapGestureEvent>.broadcast();
  final _changes = [
    for (var value = 0; value < 4; value++) StreamController<bool>.broadcast(),
  ];
  late final _moves = _event<GLMapBBox>(_listenMoves);
  late final _tiles = _event<List<int>>(_listenTiles);
  late final _tileStates = _event<GLMapTileState>(_listenTileState);

  Stream<GLMapGestureEvent> get onTap => _taps.stream;
  Stream<GLMapGestureEvent> get onLongPress => _longPresses.stream;

  /// The visible part of the map each time an animation or a deceleration ends.
  Stream<GLMapBBox> get onMapDidMove => _moves.stream;

  /// Each change of the center by a gesture; true for the last one of the gesture.
  Stream<bool> get onCenterChangedByGesture => _changes[0].stream;
  Stream<bool> get onZoomChangedByGesture => _changes[1].stream;
  Stream<bool> get onAngleChangedByGesture => _changes[2].stream;
  Stream<bool> get onPitchChangedByGesture => _changes[3].stream;

  /// Identifiers of the visible tiles each time the set changes.
  Stream<List<int>> get onVisibleTilesChanged => _tiles.stream;
  Stream<GLMapTileState> get onCenterTileStateChanged => _tileStates.stream;

  StreamController<T> _event<T>(void Function(bool listen) attach) =>
      StreamController<T>.broadcast(
        onListen: () => attach(true),
        onCancel: () {
          if (!_disposed) attach(false);
        },
      );

  void _gesture(StreamController<GLMapGestureEvent> events, Offset point) {
    if (_disposed) return;
    events.add(GLMapGestureEvent(point, makeGeoPointFromDisplayPoint(point)));
  }

  void _attachGestures() {
    if (_android) {
      final listener = a.GLMapFlutterView$Listener.implement(
        a.$GLMapFlutterView$Listener(
          onTap: (x, y) => _gesture(_taps, Offset(x / _s, y / _s)),
          onTap$async: true,
          onLongPress: (x, y) => _gesture(_longPresses, Offset(x / _s, y / _s)),
          onLongPress$async: true,
          onChangedByGesture: (value, isFinal) {
            if (!_disposed) _changes[value].add(isFinal);
          },
          onChangedByGesture$async: true,
        ),
      );
      _av.listener = listener;
      listener.release();
      return;
    }
    final view = _v;
    objc.ObjCBlock<ffi.Void Function(objc.CGPoint)> press(
      StreamController<GLMapGestureEvent> events,
    ) => i.ObjCBlock_ffiVoid_CGPoint.blocking(
      (point) => _gesture(events, Offset(point.x, point.y)),
    );
    view.onTap = press(_taps);
    view.onLongPress = press(_longPresses);
    objc.ObjCBlock<ffi.Void Function(ffi.Bool)> change(int value) =>
        i.ObjCBlock_ffiVoid_bool.blocking((isFinal) {
          if (!_disposed) _changes[value].add(isFinal);
        });
    view.onMapCenterChangedByGesture = change(0);
    view.onMapZoomChangedByGesture = change(1);
    view.onMapAngleChangedByGesture = change(2);
    view.onMapPitchChangedByGesture = change(3);
  }

  void _listenMoves(bool listen) {
    if (_android) {
      final callback = !listen
          ? null
          : a.Runnable.implement(
              a.$Runnable(
                run: () {
                  if (!_disposed) _moves.add(bbox);
                },
                run$async: true,
              ),
            );
      a.GLMapNative.setMapDidMoveCallback(_r, callback);
      callback?.release();
    } else {
      _v.mapDidMoveBlock = !listen
          ? null
          : i.ObjCBlock_ffiVoid_GLMapBBox.listener((box) {
              if (!_disposed) _moves.add(_bboxI(box));
            });
    }
  }

  void _listenTiles(bool listen) {
    if (_android) {
      final callback = !listen
          ? null
          : a.GLMapNative$ObjectCallback.implement(
              a.$GLMapNative$ObjectCallback(
                call: (value) {
                  if (_disposed || value == null) return;
                  final tiles = value as jni.JLongArray;
                  _tiles.add(tiles.getRange(0, tiles.length).toList());
                  tiles.release();
                },
                call$async: true,
              ),
            );
      a.GLMapNative.setVisibleTilesChangedCallback(_r, callback);
      callback?.release();
    } else {
      _v.visibleTilesChangedBlock = !listen
          ? null
          : i.ObjCBlock_ffiVoid_NSSet.listener((tiles) {
              if (!_disposed) {
                _tiles.add(tiles.toDartSet().cast<int>().toList());
              }
            });
    }
  }

  void _listenTileState(bool listen) {
    if (_android) {
      final callback = !listen
          ? null
          : a.Runnable.implement(
              a.$Runnable(
                run: () {
                  if (!_disposed) {
                    _tileStates.add(GLMapTileState.values[_r.centerTileState]);
                  }
                },
                run$async: true,
              ),
            );
      a.GLMapNative.setCenterTileStateChangedCallback(_r, callback);
      callback?.release();
    } else {
      _v.centerTileStateChangedBlock = !listen
          ? null
          : i.ObjCBlock_ffiVoid.listener(() {
              if (!_disposed) {
                _tileStates.add(
                  GLMapTileState.values[_v.centerTileState.value],
                );
              }
            });
    }
  }

  // Rendering.

  /// Frames per second the map actually renders.
  double get actualFps => _android ? _r.actualFps : _v.actualFPS;

  /// The next finished frame as an image, or null when the map cannot render one.
  Future<GLMapBitmap?> captureFrame() {
    final result = Completer<GLMapBitmap?>();
    void complete(Object? native) {
      if (result.isCompleted) return;
      result.complete(native == null ? null : GLMapCoreInterop.bitmap(native));
    }

    if (_android) {
      final callback = a.GLMapNative$ObjectCallback.implement(
        a.$GLMapNative$ObjectCallback(call: complete, call$async: true),
      );
      a.GLMapNative.captureFrame(_r, callback);
      callback.release();
    } else {
      _v.captureFrameWhenFinish(
        i.ObjCBlock_ffiVoid_objcObjCObjectImpl.listener(complete),
      );
    }
    return _track(result);
  }

  Future<T> _track<T>(Completer<T> result) {
    _pending.add(result);
    return result.future.whenComplete(() => _pending.remove(result));
  }

  void _dispose() {
    if (_disposed) return;
    if (_android) {
      _av.listener = null;
      a.GLMapNative.setMapDidMoveCallback(_r, null);
      a.GLMapNative.setVisibleTilesChangedCallback(_r, null);
      a.GLMapNative.setCenterTileStateChangedCallback(_r, null);
    } else {
      _v.clearBlocks();
    }
    // Detached objects can be drawn on another map.
    removeAllObjects();
    _disposed = true;
    for (final animation in _animations.toList()) {
      animation._finish(false);
    }
    for (final result in _pending.toList()) {
      if (!result.isCompleted) result.completeError(_disposedError);
    }
    _pending.clear();
    for (final events in [
      _taps,
      _longPresses,
      ..._changes,
      _moves,
      _tiles,
      _tileStates,
    ]) {
      unawaited(events.close());
    }
    _renderer?.release();
    final view = _view;
    if (view is jni.JObject) view.release();
    _view = null;
    _renderer = null;
  }
}
