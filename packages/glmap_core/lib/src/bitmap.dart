part of 'core.dart';

/// A platform image: an Android Bitmap or a UIImage.
class GLMapBitmap extends _Native {
  GLMapBitmap._(super.native, this.width, this.height, this.scale);

  /// Decodes an encoded image such as PNG or JPEG; [scale] is its pixels per logical pixel.
  factory GLMapBitmap.decode(Uint8List bytes, {double scale = 1}) {
    if (_android) {
      final data = _aBytes(bytes);
      final bitmap = a.GLMapCoreNative.decodeBitmap(data);
      data.release();
      if (bitmap == null) throw _invalidImage;
      return _fromA(bitmap, scale);
    }
    final image = i.GLMapCoreNative.imageWithData(
      bytes.toNSData(),
      scale: scale,
    );
    if (image == null) throw _invalidImage;
    return _fromI(image);
  }

  /// Wraps premultiplied RGBA pixels; [scale] is pixels per logical pixel.
  factory GLMapBitmap.fromRgba(
    Uint8List rgba,
    int width,
    int height, {
    double scale = 1,
  }) {
    if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
      throw _invalidImage;
    }
    if (_android) {
      final data = _aBytes(rgba);
      final bitmap = a.GLMapCoreNative.bitmapFromRgba(data, width, height)!;
      data.release();
      return _fromA(bitmap, scale);
    }
    final image = i.GLMapCoreNative.imageWithRGBA(
      rgba.toNSData(),
      width: width,
      height: height,
      scale: scale,
    );
    if (image == null) throw _invalidImage;
    return _fromI(image);
  }

  /// Copies a Flutter image; [scale] is its pixels per logical pixel.
  static Future<GLMapBitmap> fromImage(
    ui.Image image, {
    double scale = 1,
  }) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) throw _invalidImage;
    return GLMapBitmap.fromRgba(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      image.width,
      image.height,
      scale: scale,
    );
  }

  static const _invalidImage = GLMapException(
    GLMapErrorKind.invalidArgument,
    'Invalid image data',
  );

  /// Size in logical pixels.
  final double width, height;

  /// Pixels per logical pixel of the platform image; on Android always the screen density.
  final double scale;

  /// Encodes the image as PNG.
  Uint8List toPng() {
    if (_android) {
      final data = a.GLMapCoreNative.encodePng(_n as a.Bitmap)!;
      final result = Uint8List.fromList(
        data.getRange(0, data.length).buffer.asUint8List(),
      );
      data.release();
      return result;
    }
    return i.GLMapCoreNative.pngData(_n as i.UIImage)!.toList();
  }

  // Android draws one bitmap pixel per screen pixel, so match the screen density.
  static GLMapBitmap _fromA(a.Bitmap bitmap, double scale) {
    final width = bitmap.width / scale, height = bitmap.height / scale;
    if ((scale - _screenScale).abs() < 0.01) {
      return GLMapBitmap._(bitmap, width, height, scale);
    }
    final scaled = a.GLMapCoreNative.scaleBitmap(
      bitmap,
      (width * _screenScale).round().clamp(1, 16384),
      (height * _screenScale).round().clamp(1, 16384),
    )!;
    bitmap.release();
    return GLMapBitmap._(scaled, width, height, _screenScale);
  }

  static GLMapBitmap _fromI(i.UIImage image) {
    final size = i.GLMapCoreNative.imageSize(image);
    return GLMapBitmap._(
      image,
      size.width,
      size.height,
      i.GLMapCoreNative.imageScale(image),
    );
  }
}

jni.JByteArray _aBytes(Uint8List bytes) => jni.JByteArray(bytes.length)
  ..setRange(
    0,
    bytes.length,
    bytes.buffer.asInt8List(bytes.offsetInBytes, bytes.length),
  );
