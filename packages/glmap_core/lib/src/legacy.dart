part of 'core.dart';

// Types of the Search and Route message-channel facades. They go away when those
// packages move to the native object model; nothing else may start using them.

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

@immutable
class GLMapPlace {
  const GLMapPlace({
    required this.name,
    required this.detail,
    required this.point,
  });
  final String name, detail;
  final GLMapGeoPoint point;
}

class GLMapRequest<T> {
  GLMapRequest(this.id, this.result, this._cancel);
  final Future<void> Function() _cancel;
  final int id;
  final Future<T> result;
  Future<void> cancel() => _cancel();
}

/// Cross-package query identity; native snapshots are acquired/released by the owning map.
abstract interface class GLMapQueryTarget {
  int get viewId;
}

/// Geometry provider retained by the Route plugin; Map never imports the Route SDK.
abstract interface class GLMapTrackSource {
  int get id;
}
