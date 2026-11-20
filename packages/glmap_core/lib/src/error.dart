part of 'core.dart';

/// What failed: a native GLMapError domain, or a wrapper condition.
enum GLMapErrorKind {
  cancelled,
  http,
  system,
  curl,
  xz,
  valhalla,
  disposed,
  invalidArgument,
  notInitialized,
}

/// The error type of the GLMap wrappers.
@immutable
class GLMapException implements Exception {
  const GLMapException(this.kind, this.message, {this.code = 0});

  final GLMapErrorKind kind;

  /// Native error code inside its domain, 0 for wrapper kinds.
  final int code;
  final String message;

  bool get isCancelled => kind == GLMapErrorKind.cancelled;

  @override
  String toString() => 'GLMapException(${kind.name}, $code): $message';
}

GLMapException _androidError(a.GLMapError error, [GLMapErrorKind? kind]) {
  final result = GLMapException(
    kind ??
        (error.isCancelled
            ? GLMapErrorKind.cancelled
            : error.isHTTPError
            ? GLMapErrorKind.http
            : error.isCURLError
            ? GLMapErrorKind.curl
            : error.isXZError
            ? GLMapErrorKind.xz
            : error.isValhallaError
            ? GLMapErrorKind.valhalla
            : GLMapErrorKind.system),
    error.toString(),
    code: error.errorCode,
  );
  error.release();
  return result;
}

GLMapException _iosError(objc.NSError error, [GLMapErrorKind? kind]) {
  final domain = error.domain.toDartString();
  final code = error.code;
  return GLMapException(
    kind ??
        switch (domain) {
          'HTTP' => GLMapErrorKind.http,
          'CURL' => GLMapErrorKind.curl,
          'XZ' => GLMapErrorKind.xz,
          'Valhalla' => GLMapErrorKind.valhalla,
          // ECANCELED on Darwin.
          'ERRNO' when code == 89 => GLMapErrorKind.cancelled,
          _ => GLMapErrorKind.system,
        },
    error.localizedDescription.toDartString(),
    code: code,
  );
}

/// Runs a native call that reports failure through an NSError out parameter.
(T?, objc.NSError?) _catching<T>(T Function() call) {
  try {
    return (call(), null);
  } on objc.NSErrorException catch (exception) {
    return (null, exception.error);
  }
}
