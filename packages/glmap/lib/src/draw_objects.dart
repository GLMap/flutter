part of 'map.dart';

/// Base of everything a map draws.
abstract class GLMapDrawObject extends _MapNative {
  GLMapDrawObject._(super.native);
  GLMapController? _map;

  a.GLMapDrawObject get _ao => _n as a.GLMapDrawObject;
  i.GLMapDrawObject get _io => _n as i.GLMapDrawObject;

  /// Objects with a higher order are drawn above objects with a lower one.
  int get drawOrder => _android ? _ao.drawOrder : _io.drawOrder;

  bool get hidden => _android ? _ao.isHidden : _io.hidden;
  set hidden(bool value) => _android ? _ao.hidden = value : _io.hidden = value;

  /// Removes the object from its map and releases it.
  @override
  void dispose() {
    if (isDisposed) return;
    final map = _map;
    if (map != null && !map._disposed) map.remove(this);
    super.dispose();
  }
}

/// Base of the objects placed at one map point: image, label, balloon.
abstract class GLMapDrawable extends GLMapDrawObject {
  GLMapDrawable._(super.native) : super._();

  a.GLMapDrawable get _ad => _n as a.GLMapDrawable;
  i.GLMapDrawable get _id => _n as i.GLMapDrawable;

  /// Position in internal map units. Animated when set inside [GLMapController.animate].
  GLMapPoint get position =>
      _android ? _pointA(_ad.position!) : _pointI(_id.position);
  set position(GLMapPoint value) {
    final animation = GLMapAnimation._current;
    if (_android) {
      final point = _aPoint(value);
      animation == null
          ? _ad.position = point
          : animation._a.setPosition(_ad, point);
      point.release();
    } else {
      animation == null
          ? _id.position = _iPoint(value)
          : animation._i.setPosition(_iPoint(value), forDrawable: _id);
    }
  }

  /// Scale factor. Animated when set inside [GLMapController.animate].
  double get scale => _android ? _ad.scale : _id.scale;
  set scale(double value) {
    final animation = GLMapAnimation._current;
    if (_android) {
      animation == null ? _ad.scale = value : animation._a.setScale(_ad, value);
    } else {
      animation == null
          ? _id.scale = value
          : animation._i.setScale(value, forDrawable: _id);
    }
  }

  /// Rotation in degrees. Animated when set inside [GLMapController.animate].
  double get angle => _android ? _ad.angle : _id.angle;
  set angle(double value) {
    final animation = GLMapAnimation._current;
    if (_android) {
      animation == null ? _ad.angle = value : animation._a.setAngle(_ad, value);
    } else {
      animation == null
          ? _id.angle = value
          : animation._i.setAngle(value, forDrawable: _id);
    }
  }

  /// The point of the object, in logical pixels from its bottom left corner, shown at [position].
  /// Animated when set inside [GLMapController.animate].
  Offset get offset {
    if (!_android) {
      final value = _id.offset;
      return Offset(value.x, value.y);
    }
    final value = _pointA(_ad.offset);
    return Offset(value.x / _s, value.y / _s);
  }

  set offset(Offset value) {
    final animation = GLMapAnimation._current;
    if (_android) {
      final x = (value.dx * _s).round(), y = (value.dy * _s).round();
      animation == null
          ? _ad.setOffset(x, y)
          : animation._a.setOffset(_ad, x, y);
    } else {
      animation == null
          ? _id.offset = _iOffset(value)
          : animation._i.setOffset(_iOffset(value), forDrawable: _id);
    }
  }

  bool get rotatesWithMap => _android ? _ad.rotatesWithMap : _id.rotatesWithMap;
  set rotatesWithMap(bool value) =>
      _android ? _ad.rotatesWithMap = value : _id.rotatesWithMap = value;

  GLMapTransformMode get transformMode =>
      GLMapTransformMode.values[_android
          ? _ad.transformMode
          : _id.transformMode.value];
  set transformMode(GLMapTransformMode value) => _android
      ? _ad.transformMode = value.index
      : _id.transformMode = i.GLMapTransformMode.fromValue(value.index);

  /// Width in logical pixels; 0 until the content is prepared, which happens on a map and takes a few frames.
  double get width => _android ? _ad.width / _s : _id.size.width;

  /// Height in logical pixels; 0 until the content is prepared.
  double get height => _android ? _ad.height / _s : _id.size.height;
}

/// An image at a map point.
class GLMapImage extends GLMapDrawable {
  GLMapImage([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapImage(drawOrder)
            : i.GLMapImage.alloc().initWithDrawOrder(drawOrder),
      );

  a.GLMapImage get _a => _n as a.GLMapImage;
  i.GLMapImage get _i => _n as i.GLMapImage;

  void setImage(GLMapBitmap image) => _android
      ? _a.bitmap = _aBitmap(image)
      : _i.setImage(_iImage(image), completion: null);

  /// Colour blended over the image; transparent keeps the image as is.
  Color get tint => _android ? _colorA(_a.tint) : _colorI(_i.tint);
  set tint(Color value) =>
      _android ? _a.tint = _aColor(value) : _i.tint = _iColor(value);
}

/// A text at a map point.
class GLMapLabel extends GLMapDrawable {
  GLMapLabel([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapLabel(drawOrder)
            : i.GLMapLabel.alloc().initWithDrawOrder(drawOrder),
      );

  void setText(String text, GLMapVectorStyle style) {
    if (_android) {
      final value = text.toJString();
      (_n as a.GLMapLabel).setText$1(value, _aStyle(style));
      value.release();
    } else {
      (_n as i.GLMapLabel).setText(
        text.toNSString(),
        withStyle: _iStyle(style),
        completion: null,
      );
    }
  }
}

/// A text callout with a stretchable background image.
class GLMapBalloon extends GLMapDrawable {
  GLMapBalloon([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapBalloon(drawOrder)
            : i.GLMapBalloon.alloc().initWithDrawOrder(drawOrder),
      );

  a.GLMapBalloon get _a => _n as a.GLMapBalloon;
  i.GLMapBalloon get _i => _n as i.GLMapBalloon;

  /// Sets the background; [insets] mark the borders that are not stretched.
  void setBackgroundImage(GLMapBitmap image, EdgeInsets insets) {
    if (_android) {
      final rect = _aInsets(insets);
      _a.setBackgroundBitmap(_aBitmap(image), rect);
      rect.release();
    } else {
      _i.setBackgroundImage(_iImage(image), insets: _iInsets(insets));
    }
  }

  /// Sets the text; [insets] are the paddings around it.
  void setText(String text, GLMapVectorStyle style, EdgeInsets insets) {
    if (_android) {
      final value = text.toJString(), rect = _aInsets(insets);
      _a.setText(value, _aStyle(style), rect, null);
      value.release();
      rect.release();
    } else {
      _i.setText(
        text.toNSString(),
        withStyle: _iStyle(style),
        insets: _iInsets(insets),
        completion: null,
      );
    }
  }

  /// The direction, in degrees, the balloon avoids when it picks its side.
  set referenceAngle(double value) =>
      _android ? _a.referenceAngle = value : _i.setReferenceAngle(value);

  /// Sets the places the balloon may take as x, y, dx, dy per place, the form [GLMapTrackData.sample] returns:
  /// a position in internal map units and a direction. The first place that fits the view without covering
  /// another balloon becomes its position; an empty list clears the places.
  void setPossiblePositions(Float64List positions) {
    final length = positions.length;
    if (length % 4 != 0) {
      throw const GLMapException(
        GLMapErrorKind.invalidArgument,
        'Possible positions need four values per place',
      );
    }
    if (_android) {
      final values = jni.JDoubleArray(length)..setRange(0, length, positions);
      _a.possiblePositions = values;
      values.release();
      return;
    }
    final data = malloc<ffi.Double>(length);
    try {
      data.asTypedList(length).setAll(0, positions);
      _i.setPossiblePositions(data.cast(), count: length ~/ 4);
    } finally {
      malloc.free(data);
    }
  }

  /// Whether the possible position nearest to the center of the view is taken instead of the first one that fits.
  set placeToCenter(bool value) =>
      _android ? _a.placeToCenter = value : _i.setPlaceToCenter(value);
}

/// An arrow head drawn at a point of a line.
class GLMapLineArrow extends GLMapDrawable {
  GLMapLineArrow([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapLineArrow(drawOrder)
            : i.GLMapLineArrow.alloc().initWithDrawOrder(drawOrder),
      );

  a.GLMapLineArrow get _a => _n as a.GLMapLineArrow;
  i.GLMapLineArrow get _i => _n as i.GLMapLineArrow;

  void setLineStyle(GLMapVectorStyle style, GLMapBitmap headImage) => _android
      ? _a.setLineStyle(_aStyle(style), _aBitmap(headImage))
      : _i.setLineStyle(_iStyle(style), headImage: _iImage(headImage));

  /// Draws [line] up to its point [index], where the head is placed.
  void setLine(GLMapVectorObject line, int index) {
    final native = GLMapCoreInterop.handle(line);
    _android
        ? _a.setLine$1(native as a.GLMapVectorObject, index)
        : _i.setLine(
            i.GLMapVectorLine.as(native as objc.ObjCObject),
            index: index,
          );
  }
}

/// A scale ruler fixed to a corner of the map view.
class GLMapScaleRuler extends GLMapDrawObject {
  GLMapScaleRuler([int drawOrder = 0])
    : super._(
        _android
            ? a.GLMapScaleRuler(drawOrder)
            : i.GLMapScaleRuler.alloc().initWithDrawOrder(drawOrder),
      );

  a.GLMapScaleRuler get _a => _n as a.GLMapScaleRuler;
  i.GLMapScaleRuler get _i => _n as i.GLMapScaleRuler;

  /// Places the ruler; [paddings] and [maxWidth] are in logical pixels.
  void setPlacement(
    GLMapPlacement placement,
    Offset paddings,
    double maxWidth,
  ) => _android
      ? _a.setPlacement(
          placement.index,
          paddings.dx.round(),
          paddings.dy.round(),
          maxWidth,
        )
      : _i.setPlacement(
          i.GLMapPlacement.fromValue(placement.index),
          paddings: _iOffset(paddings),
          maxWidth: maxWidth,
        );

  void setBottomText(String? text) {
    if (_android) {
      final value = text?.toJString();
      _a.bottomText = value;
      value?.release();
    } else {
      _i.setBottomText(text?.toNSString());
    }
  }

  void setBottomTextStyle(GLMapVectorStyle style) => _android
      ? _a.bottomTextStyle = _aStyle(style)
      : _i.setBottomTextStyle(_iStyle(style));
}

/// Renders SVG images with the SDK's renderer.
abstract final class GLMapVectorImageFactory {
  /// Renders an SVG among the app assets, or returns null when it cannot be read.
  /// [scale] multiplies its size in logical pixels; [tint] is blended over its colours.
  static GLMapBitmap? imageFromSvg(
    String asset, {
    double scale = 1,
    Color? tint,
  }) {
    if (_android) {
      final name = asset.toJString();
      final bitmap = a.GLMapNative.renderSvgAsset(
        name,
        scale * _s,
        tint == null ? 0 : _aColor(tint),
      );
      name.release();
      return bitmap == null ? null : GLMapCoreInterop.bitmap(bitmap);
    }
    final image = i.GLMapFlutterNative.imageFromSvgAsset(
      asset.toNSString(),
      scale: scale,
      tint: tint == null
          ? (ffi.Struct.create<i.GLMapColor>()..color = 0)
          : _iColor(tint),
    );
    return image == null ? null : GLMapCoreInterop.bitmap(image);
  }
}
