part of 'map.dart';

/// Lines, polygons and points styled by a MapCSS style sheet.
class GLMapVectorLayer extends GLMapDrawable {
  GLMapVectorLayer([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapVectorLayer(drawOrder)
            : i.GLMapVectorLayer.alloc().initWithDrawOrder(drawOrder),
      );

  a.GLMapVectorLayer get _a => _n as a.GLMapVectorLayer;
  i.GLMapVectorLayer get _i => _n as i.GLMapVectorLayer;
  double _simplification = 1.5;

  /// Tolerance, in points, of the geometry simplification done for the current zoom; 0 keeps every vertex.
  double get simplification => _android ? _simplification : _i.simplification;
  set simplification(double value) {
    _simplification = value;
    _android ? _a.simplification = value : _i.simplification = value;
  }

  /// Replaces the content with [objects]. A newer call supersedes one that is still preparing.
  Future<GLMapDrawObjectUpdateResult> setVectorObjects(
    GLMapVectorObjectList objects,
    GLMapVectorCascadeStyle style,
  ) {
    final result = Completer<GLMapDrawObjectUpdateResult>();
    final native = GLMapCoreInterop.handle(objects);
    if (_android) {
      _a.setVectorObjects(
        native as a.GLMapVectorObjectList,
        _aCascade(style),
        _completion(result) as a.GLMapDrawObject$UpdateCompletion,
      );
    } else {
      _i.setVectorObjects(
        i.GLMapVectorObjectArray.as(native as objc.ObjCObject),
        withStyle: _iCascade(style),
        completion:
            _completion(result) as objc.ObjCBlock<ffi.Void Function(ffi.Uint8)>,
      );
    }
    return result.future;
  }

  /// Replaces the content with one object.
  Future<GLMapDrawObjectUpdateResult> setVectorObject(
    GLMapVectorObject object,
    GLMapVectorCascadeStyle style,
  ) {
    final result = Completer<GLMapDrawObjectUpdateResult>();
    final native = GLMapCoreInterop.handle(object);
    if (_android) {
      _a.setVectorObject(
        native as a.GLMapVectorObject,
        _aCascade(style),
        _completion(result) as a.GLMapDrawObject$UpdateCompletion,
      );
    } else {
      _i.setVectorObject(
        i.GLMapVectorObject.as(native as objc.ObjCObject),
        withStyle: _iCascade(style),
        completion:
            _completion(result) as objc.ObjCBlock<ffi.Void Function(ffi.Uint8)>,
      );
    }
    return result.future;
  }
}

/// A track line with a progress part.
class GLMapTrack extends GLMapDrawObject {
  GLMapTrack([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapTrack.new$1(drawOrder)
            : i.GLMapTrack.alloc().initWithDrawOrder(drawOrder),
      );

  a.GLMapTrack get _a => _n as a.GLMapTrack;
  i.GLMapTrack get _i => _n as i.GLMapTrack;
  // Android reads the colour set before the last frame, so the last colour set is kept.
  Color _progressColor = const Color(0x00000000);

  /// Sets the points and the line style; null [data] clears the track.
  void setData(GLMapTrackData? data, GLMapVectorStyle style) {
    final native = data == null ? null : GLMapCoreInterop.handle(data);
    _android
        ? _a.setData(native as a.GLMapTrackData?, _aStyle(style), null)
        : _i.setData(
            native == null
                ? null
                : i.GLMapTrackData.as(native as objc.ObjCObject),
            style: _iStyle(style),
            completion: null,
          );
  }

  set style(GLMapVectorStyle value) => _android
      ? _a.style = _aStyle(value)
      : _i.setStyle(_iStyle(value), completion: null);

  /// Colour of the part before [progressIndex].
  Color get progressColor =>
      _android ? _progressColor : _colorI(_i.progressColor);
  set progressColor(Color value) {
    _progressColor = value;
    _android
        ? _a.progressColor = _aColor(value)
        : _i.progressColor = _iColor(value);
  }

  /// Point index, with a fraction, where the passed part of the track ends; NaN, the default, leaves it unset.
  double get progressIndex => _android ? _a.progressIndex : _i.progressIndex;
  set progressIndex(double value) =>
      _android ? _a.progressIndex = value : _i.progressIndex = value;

  /// Point index, with a fraction, after which the track is drawn in [progressColor] again; NaN, the default, leaves it unset.
  double get progressEndIndex =>
      _android ? _a.progressEndIndex : _i.progressEndIndex;
  set progressEndIndex(double value) =>
      _android ? _a.progressEndIndex = value : _i.progressEndIndex = value;
}

/// Named marker images that a marker layer's style sheet refers to.
class GLMapMarkerStyleCollection extends _MapNative {
  GLMapMarkerStyleCollection()
    : super(
        _android
            ? a.GLMapMarkerStyleCollection()
            : i.GLMapMarkerStyleCollection.alloc().init(),
      );

  /// Adds an image under [name] and returns the index of the new style.
  int addStyle(String name, GLMapBitmap image) {
    if (_android) {
      final value = name.toJString();
      final marker = a.GLMapMarkerImage.new$1(value, _aBitmap(image));
      final index = (_n as a.GLMapMarkerStyleCollection).addStyle$2(marker);
      value.release();
      marker.release();
      return index;
    }
    final collection = _n as i.GLMapMarkerStyleCollection;
    final index = collection.addStyleWithImage(_iImage(image));
    collection.setStyleName(name.toNSString(), forStyleIndex: index);
    return index;
  }
}

/// Markers made from vector objects; a MapCSS style sheet picks their images and texts by tags.
class GLMapMarkerLayer extends GLMapDrawObject {
  GLMapMarkerLayer(
    GLMapVectorObjectList objects,
    GLMapVectorCascadeStyle cascadeStyle,
    GLMapMarkerStyleCollection styleCollection, {
    double clusteringRadius = 0,
    int drawOrder = 0,
  }) : _objects = objects,
       _cascadeStyle = cascadeStyle,
       _styleCollection = styleCollection,
       _clusteringRadius = clusteringRadius,
       super._(
         _android
             ? a.GLMapMarkerLayer.new$1(
                 GLMapCoreInterop.handle(objects) as a.GLMapVectorObjectList,
                 _aCascade(cascadeStyle),
                 styleCollection._n as a.GLMapMarkerStyleCollection,
                 clusteringRadius,
                 drawOrder,
               )
             : i.GLMapMarkerLayer.alloc().initWithVectorObjects$1(
                 _iObjects(objects),
                 cascadeStyle: _iCascade(cascadeStyle),
                 styleCollection:
                     styleCollection._n as i.GLMapMarkerStyleCollection,
                 clusteringRadius: clusteringRadius,
                 drawOrder: drawOrder,
               ),
       );

  GLMapVectorObjectList _objects;
  final GLMapVectorCascadeStyle _cascadeStyle;
  GLMapMarkerStyleCollection _styleCollection;
  final double _clusteringRadius;

  a.GLMapMarkerLayer get _a => _n as a.GLMapMarkerLayer;
  i.GLMapMarkerLayer get _i => _n as i.GLMapMarkerLayer;

  static i.GLMapVectorObjectArray _iObjects(GLMapVectorObjectList objects) =>
      i.GLMapVectorObjectArray.as(
        GLMapCoreInterop.handle(objects) as objc.ObjCObject,
      );

  /// Markers within [maxDistance] logical pixels of [point] on [map].
  List<GLMapVectorObject> objectsNearPoint(
    GLMapController map,
    GLMapPoint point,
    double maxDistance,
  ) {
    if (_android) {
      final found = a.GLMapNative.objectsNearPoint(
        _a,
        map._r,
        point.x,
        point.y,
        maxDistance,
      )!;
      final result = [
        for (var n = 0; n < found.length; n++)
          GLMapCoreInterop.vectorObject(found[n]!),
      ];
      found.release();
      return result;
    }
    final found = i.GLMapFlutterNative.objectsOfLayer(
      _i,
      atMapView: map._v,
      nearPoint: _iPoint(point),
      distance: maxDistance,
    );
    return [
      for (var n = 0; n < found.count; n++)
        GLMapCoreInterop.vectorObject(found.objectAtIndex(n)),
    ];
  }

  /// Whether [object] is currently drawn as part of a cluster.
  bool markerIsGrouped(GLMapVectorObject object) {
    final native = GLMapCoreInterop.handle(object);
    return _android
        ? _a.markerIsGrouped(native as jni.JObject)
        : _i.markerIsGrouped(native as objc.ObjCObject);
  }

  /// Replaces the markers with [objects], keeping the styles and the clustering radius.
  void replace(GLMapVectorObjectList objects) {
    if (_android) {
      _a.replaceWithVectorObjects(
        GLMapCoreInterop.handle(objects) as a.GLMapVectorObjectList,
        _aCascade(_cascadeStyle),
        _styleCollection._n as a.GLMapMarkerStyleCollection,
        _clusteringRadius,
      );
    } else {
      i.GLMapFlutterNative.replaceObjects(
        _iObjects(_objects),
        ofLayer: _i,
        with$: _iObjects(objects),
      );
    }
    _objects = objects;
  }

  /// Replaces the marker images.
  void changeStyle(GLMapMarkerStyleCollection styleCollection) {
    _android
        ? _a.changeStyle(styleCollection._n as a.GLMapMarkerStyleCollection)
        : _i.changeStyle(
            styleCollection._n as i.GLMapMarkerStyleCollection,
            completion: null,
          );
    _styleCollection = styleCollection;
  }
}
