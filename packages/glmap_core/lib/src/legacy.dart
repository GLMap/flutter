part of 'core.dart';

// Types of the Route message-channel facade. They go away when that package
// moves to the native object model; nothing else may start using them.

@immutable
class GLMapBounds {
  const GLMapBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });
  final double south, west, north, east;
}

class GLMapRequest<T> {
  GLMapRequest(this.id, this.result, this._cancel);
  final Future<void> Function() _cancel;
  final int id;
  final Future<T> result;
  Future<void> cancel() => _cancel();
}

/// Geometry provider retained by the Route plugin; Map never imports the Route SDK.
abstract interface class GLMapTrackSource {
  int get id;
}
