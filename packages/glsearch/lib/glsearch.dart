import 'package:glmap_core/glmap_core.dart';
import 'package:flutter/widgets.dart' show Offset;

import 'src/search.g.dart';

export 'package:glmap_core/glmap_core.dart';

void _validateCoordinate(double lat, double lon) {
  if (!lat.isFinite ||
      lat < -90 ||
      lat > 90 ||
      !lon.isFinite ||
      lon < -180 ||
      lon > 180) {
    throw ArgumentError('Expected finite WGS84 latitude/longitude');
  }
}

GeoMessage _geo(GLMapGeoPoint p) {
  _validateCoordinate(p.lat, p.lon);
  return GeoMessage(latitude: p.lat, longitude: p.lon);
}

GLMapPlace _place(PlaceMessage p) => GLMapPlace(
  name: p.name,
  detail: p.detail,
  point: GLMapGeoPoint(p.point.latitude, p.point.longitude),
);

class GLSearch {
  static final _api = SearchHostApi();
  static int _nextRequest = 0;
  static GLMapRequest<List<GLMapPlace>> search(
    String text, {
    required GLMapGeoPoint center,
    bool offline = true,
    bool autocomplete = false,
    List<String> categories = const [],
  }) {
    final id = ++_nextRequest;
    return GLMapRequest(
      id,
      _api
          .search(id, text, offline, autocomplete, _geo(center), categories)
          .then((items) => items.map(_place).toList(growable: false)),
      () => _api.cancelRequest(id),
    );
  }

  static Future<GLMapPlace?> pickObject(
    GLMapQueryTarget map,
    Offset point,
  ) async {
    final hit = await _api.pickObject(map.viewId, point.dx, point.dy);
    return hit == null ? null : _place(hit);
  }
}

extension GLSearchMapQueries on GLMapQueryTarget {
  Future<GLMapPlace?> pickObject(Offset point) =>
      GLSearch.pickObject(this, point);
}
