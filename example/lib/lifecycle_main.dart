import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:glmap/glmap.dart';

import 'demo/common.dart' show centeredImage, pinImage;

Future<Map<String, dynamic>> loadLifecycleFixture() async =>
    jsonDecode(await rootBundle.loadString('assets/stage-a.json'))
        as Map<String, dynamic>;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GLMapSDK.initialize(
    apiKey: const String.fromEnvironment('GLMAP_API_KEY'),
  );
  runApp(LifecycleApp(fixture: await loadLifecycleFixture()));
}

class LifecycleApp extends StatelessWidget {
  const LifecycleApp({super.key, required this.fixture});
  final Map<String, dynamic> fixture;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'GLMap lifecycle sample',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff2650d6)),
    home: LifecycleScreen(fixture: fixture),
  );
}

/// Camera, overlays and repeated disposal using the same public map as the catalog.
class LifecycleScreen extends StatefulWidget {
  const LifecycleScreen({super.key, required this.fixture});
  final Map<String, dynamic> fixture;

  @override
  State<LifecycleScreen> createState() => LifecycleScreenState();
}

class LifecycleScreenState extends State<LifecycleScreen> {
  GLMapController? controller;
  final owned = <GLNativeObject>[];
  int taps = 0;
  String status = 'Creating native map…';
  int generation = 0;
  bool visible = true;
  bool panel = true;

  Map<String, dynamic> get camera =>
      widget.fixture['camera'] as Map<String, dynamic>;

  Future<void> prepare(GLMapController current) async {
    try {
      current.onTap.listen((_) => taps++);
      final objects = GLMapVectorObject.createFromGeoJSON(
        jsonEncode(widget.fixture['track']),
      );
      final style = GLMapVectorCascadeStyle.createStyle(
        'line{width:4pt;color:#E74C3C;}',
      );
      final layer = GLMapVectorLayer(1);
      owned.addAll([layer, objects, style]);
      current.add(layer);
      await layer.setVectorObjects(objects, style);
      if (!mounted || controller != current) return;
      final marker = widget.fixture['marker'] as Map<String, dynamic>;
      final pin = await pinImage();
      owned.add(pin);
      if (!mounted || controller != current) return;
      final image = centeredImage(pin, drawOrder: 2)
        ..position = GLMapPoint.fromGeoPoint(
          GLMapGeoPoint(
            (marker['latitude'] as num).toDouble(),
            (marker['longitude'] as num).toDouble(),
          ),
        );
      owned.add(image);
      current.add(image);
      await refresh();
    } catch (error) {
      if (mounted && controller == current) {
        setState(() => status = 'ERROR: $error');
      }
    }
  }

  Future<void> refresh() async {
    final current = controller;
    if (current == null) return;
    try {
      final state = await current.captureState();
      final center = state.geoCenter;
      final text =
          'GLMap · taps $taps · zoom ${state.zoom.toStringAsFixed(2)}\n'
          'lat ${center.lat.toStringAsFixed(4)} · lon ${center.lon.toStringAsFixed(4)} · angle ${state.angle.toStringAsFixed(1)}';
      state.dispose();
      if (!mounted || current != controller) return;
      setState(() => status = text);
    } catch (error) {
      if (mounted && current == controller) {
        setState(() => status = 'ERROR: $error');
      }
    }
  }

  Future<void> resetCamera() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final current = controller;
    if (current == null) return;
    try {
      current
        ..mapGeoCenter = GLMapGeoPoint(
          (camera['latitude'] as num).toDouble(),
          (camera['longitude'] as num).toDouble(),
        )
        ..mapZoom = (camera['zoom'] as num).toDouble()
        ..mapAngle = 0
        ..mapPitch = 0;
      if (mounted && current == controller) await refresh();
    } catch (error) {
      if (mounted && current == controller) {
        setState(() => status = 'ERROR: $error');
      }
    }
  }

  void releaseObjects() {
    for (final object in owned.reversed) {
      object.dispose();
    }
    owned.clear();
  }

  @override
  void dispose() {
    releaseObjects();
    super.dispose();
  }

  void toggleMap() => setState(() {
    releaseObjects();
    taps = 0;
    visible = !visible;
    controller = null;
    generation++;
    status = visible ? 'Creating native map…' : 'Native map disposed';
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('GLMap · Lifecycle'),
      actions: [
        IconButton(
          key: const Key('toggle-panel'),
          tooltip: 'Toggle overlay',
          icon: const Icon(Icons.layers),
          onPressed: () => setState(() => panel = !panel),
        ),
      ],
    ),
    body: Stack(
      children: [
        Positioned.fill(
          child: visible
              ? GLMap(
                  key: ValueKey('map-$generation'),
                  initialCenter: GLMapGeoPoint(
                    (camera['latitude'] as num).toDouble(),
                    (camera['longitude'] as num).toDouble(),
                  ),
                  initialZoom: (camera['zoom'] as num).toDouble(),
                  onCreated: (value) {
                    controller = value;
                    prepare(value);
                  },
                )
              : const Center(
                  child: Text('Map removed. Open it again to test disposal.'),
                ),
        ),
        if (panel)
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Prague → Vienna → Budapest',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const TextField(
                      key: Key('search-field'),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'Keyboard / overlay test',
                      ),
                    ),
                    Semantics(
                      identifier: 'native-state',
                      container: true,
                      child: Text(
                        status,
                        key: const Key('status'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (panel)
          Positioned(
            bottom: 12,
            left: 12,
            right: 12,
            child: SafeArea(
              top: false,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  FilledButton(
                    key: const Key('reset-camera'),
                    onPressed: resetCamera,
                    child: const Text('Reset'),
                  ),
                  FilledButton(
                    key: const Key('refresh-state'),
                    onPressed: refresh,
                    child: const Text('Read state'),
                  ),
                  FilledButton(
                    key: const Key('toggle-map'),
                    onPressed: toggleMap,
                    child: Text(visible ? 'Close map' : 'Open map'),
                  ),
                  FilledButton(
                    key: const Key('navigate'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => Scaffold(
                          appBar: AppBar(title: const Text('Navigation test')),
                          body: Center(
                            child: FilledButton(
                              key: const Key('back-to-map'),
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Back to map'),
                            ),
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Next screen'),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
