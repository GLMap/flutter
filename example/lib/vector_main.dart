import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:glmap/glmap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GLMapSDK.initialize(
    apiKey: const String.fromEnvironment('GLMAP_API_KEY'),
  );
  final fixture = jsonDecode(
    await rootBundle.loadString('assets/stage-a.json'),
  ) as Map<String, dynamic>;
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: VectorDemo(fixture: fixture),
    ),
  );
}

class VectorDemo extends StatefulWidget {
  const VectorDemo({super.key, required this.fixture});
  final Map<String, dynamic> fixture;
  @override
  State<VectorDemo> createState() => _VectorDemoState();
}

class _VectorDemoState extends State<VectorDemo> {
  GLMapController? controller;
  GLMapVectorLayer? layer;
  GLMapVectorObjectList? objects;
  String status = 'Creating map…';
  bool busy = false;
  static const green = 'line{width:8pt;color:#00AA44;}';
  static const blue = 'line{width:5pt;color:#2650D6;}';

  Future<void> action(String name, Future<Object?> Function() operation) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = await operation();
      if (mounted) setState(() => status = '$name: ${result ?? 'done'}');
    } catch (error) {
      if (mounted) setState(() => status = '$name: $error');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String> apply(GLMapVectorLayer target, String css) async {
    final style = GLMapVectorCascadeStyle.createStyle(css);
    try {
      return (await target.setVectorObjects(objects!, style)).name;
    } finally {
      style.dispose();
    }
  }

  Future<String> draw() async {
    objects ??= GLMapVectorObject.createFromGeoJSON(
      jsonEncode(widget.fixture['track']),
    );
    var target = layer;
    if (target == null) {
      target = GLMapVectorLayer(3);
      controller!.add(target);
      setState(() => layer = target);
    }
    return apply(target, green);
  }

  @override
  void dispose() {
    layer?.dispose();
    objects?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GLMap · Dart vector layer')),
    body: Stack(
      children: [
        Positioned.fill(
          child: GLMap(
            initialCenter: GLMapGeoPoint(
              (widget.fixture['camera']['latitude'] as num).toDouble(),
              (widget.fixture['camera']['longitude'] as num).toDouble(),
            ),
            initialZoom: (widget.fixture['camera']['zoom'] as num).toDouble(),
            onCreated: (value) {
              controller = value;
              action('Draw', draw);
            },
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: 12,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(status),
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: SafeArea(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: busy || controller == null
                      ? null
                      : () => action('Draw', draw),
                  child: const Text('Draw'),
                ),
                FilledButton(
                  onPressed: busy || layer == null
                      ? null
                      : () => action('Restyle', () => apply(layer!, blue)),
                  child: const Text('Restyle'),
                ),
                FilledButton(
                  onPressed: busy || layer == null
                      ? null
                      : () => action('Remove', () async {
                          final current = layer!;
                          setState(() => layer = null);
                          current.dispose();
                          return null;
                        }),
                  child: const Text('Remove'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
