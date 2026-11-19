import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';

const podgorica = GLMapGeoPoint(42.4341, 19.26);

bool _initialized = false;

/// Initializes the SDK once per test process and registers the bundled map.
Future<void> initializeSdk() async {
  if (_initialized) return;
  await GLMapSDK.initialize(
    apiKey: const String.fromEnvironment('GLMAP_API_KEY'),
  );
  try {
    await GLMapSDK.addAssetDataSet('assets/Montenegro.vm', GLMapDataSet.map);
  } on PlatformException {
    // The dataset stays registered when a suite runs twice in one process.
  }
  _initialized = true;
}

Matcher throwsGLMap(GLMapErrorKind kind) =>
    throwsA(isA<GLMapException>().having((e) => e.kind, 'kind', kind));

final throwsDisposed = throwsGLMap(GLMapErrorKind.disposed);

/// Lets the native map render for [milliseconds] of wall-clock time.
Future<void> frames(WidgetTester tester, [int milliseconds = 300]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  await tester.pump();
}

/// Pumps one map and waits until it has rendered its first frame.
Future<GLMapController> pumpMap(
  WidgetTester tester, {
  GLMapGeoPoint center = podgorica,
  double zoom = 12,
}) async {
  await initializeSdk();
  GLMapController? map;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: GLMap(
          initialCenter: center,
          initialZoom: zoom,
          onCreated: (value) => map = value,
        ),
      ),
    ),
  );
  return rendered(tester, () => map);
}

/// Waits until the map returned by [map] has rendered a frame.
Future<GLMapController> rendered(
  WidgetTester tester,
  GLMapController? Function() map,
) async {
  for (var n = 0; n < 200 && map() == null; n++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  final controller = map();
  if (controller == null) throw TestFailure('The native map was not created');
  final state = await controller.captureState().timeout(
    const Duration(seconds: 10),
  );
  state.dispose();
  await tester.pump(const Duration(milliseconds: 100));
  return controller;
}
