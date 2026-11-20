part of 'map.dart';

/// Shows a native GLMap view and hands out its [GLMapController].
///
/// Call `GLMapManager.initialize` before the first map is built.
class GLMap extends StatefulWidget {
  const GLMap({
    super.key,
    this.initialCenter,
    this.initialZoom,
    this.gestureRecognizers,
    required this.onCreated,
  });

  /// Camera of the first frame; set later values through the controller.
  final GLMapGeoPoint? initialCenter;
  final double? initialZoom;

  /// Gestures the map competes for; by default it takes every gesture that starts on it.
  final Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers;

  /// Called once the native map exists. The controller stays valid until the widget is removed.
  final ValueChanged<GLMapController> onCreated;

  @override
  State<GLMap> createState() => _GLMapState();
}

class _GLMapState extends State<GLMap> {
  static const _viewType = 'software.globus.glmap/view';
  static int _lastId = 0;

  // Platform view ids repeat between engines of one process; the engine id tells them apart.
  final int _nativeId =
      ((PlatformDispatcher.instance.engineId ?? 0) << 32) | ++_lastId;
  GLMapController? _controller;

  void _created(int id) {
    if (!mounted) return;
    _controller?._dispose();
    final controller = _controller = GLMapController._(id, _nativeId);
    widget.onCreated(controller);
  }

  @override
  void dispose() {
    _controller?._dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final center = widget.initialCenter;
    final params = <String, Object>{
      'id': _nativeId,
      if (center != null) 'center': [center.lat, center.lon],
      'zoom': ?widget.initialZoom,
    };
    final gestures =
        widget.gestureRecognizers ??
        <Factory<OneSequenceGestureRecognizer>>{
          Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
        };
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidView(
        viewType: _viewType,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _created,
        gestureRecognizers: gestures,
      ),
      TargetPlatform.iOS => UiKitView(
        viewType: _viewType,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _created,
        gestureRecognizers: gestures,
      ),
      _ => const Center(child: Text('GLMap supports iOS and Android.')),
    };
  }
}
