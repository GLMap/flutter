import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:glsearch/glsearch.dart';
import 'package:glroute/glroute.dart';
import 'package:integration_test/integration_test.dart';

import 'package:glmap_example/demo/area_downloads.dart';
import 'package:glmap_example/demo/common.dart';
import 'package:glmap_example/demo/routing_examples.dart';

// Run online_test.dart with --no-uninstall first. This is a separate process:
// no bundled datasets, catalog refresh or download calls are allowed here.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('restores downloaded data and routes offline after relaunch', (
    tester,
  ) async {
    GLMapManager.initialize(const String.fromEnvironment('GLMAP_API_KEY'));
    await restoreAreas();
    final places = await GLSearchRequest(
      GLSearchRequestType.search,
      'Podgorica',
      center: podgorica,
    ).startOffline().timeout(const Duration(seconds: 30));
    final found = places.length;
    places.dispose();
    expect(found, greaterThan(0));
    final request = GLRouteRequest()
      ..addPoint(GLRoutePoint(sampleLine.first))
      ..addPoint(GLRoutePoint(sampleLine.last));
    final route = await request
        .startOffline(await rootBundle.loadString('assets/valhalla.json'))
        .timeout(const Duration(seconds: 60));
    request.dispose();
    final tracker = GLRouteTracker(route);
    try {
      expect(route.length, inExclusiveRange(1000, 20000));
      final points = route.points();
      tracker.updateLocation(GLMapPoint(points[0], points[1]).toGeoPoint());
      expect(tracker.onRoute, isTrue);
      final start = tracker.progressIndex;
      tracker.updateLocation(
        GLMapPoint(points[points.length - 2], points.last).toGeoPoint(),
      );
      expect(tracker.progressIndex, greaterThan(start));
      expect(tracker.remainingDistance, lessThan(10));
      debugPrint(
        'OFFLINE_RELAUNCH_PASS places=$found distance=${route.length} progress=$start/${tracker.progressIndex}',
      );
    } finally {
      tracker.dispose();
      route.dispose();
    }

    Future<void> settle() async {
      for (var i = 0; i < 300; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (i > 10 && find.byType(LinearProgressIndicator).evaluate().isEmpty) {
          return;
        }
      }
      throw TestFailure('Demo operation did not finish');
    }

    // Exercise the actual route demo controls against the restored data.
    await tester.pumpWidget(const MaterialApp(home: RouteBuildingDemo()));
    await settle();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.tap(find.text('Build route'));
    await settle();
    expect(find.text('3.56 km · 8 min'), findsOneWidget);

    const screenshots = bool.fromEnvironment('DEMO_SCREENSHOTS');
    if (screenshots) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await binding.convertFlutterSurfaceToImage();
        await tester.pump();
      }
      await binding.takeScreenshot(
        '${defaultTargetPlatform.name}-offline-road-route',
      );
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    GLMapController? map;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('Downloaded terrain · offline')),
          body: GLMap(
            initialCenter: const GLMapGeoPoint(42.446, 19.271),
            initialZoom: 15,
            onCreated: (controller) => map = controller,
          ),
        ),
      ),
    );
    for (var i = 0; i < 100 && map == null; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(map, isNotNull);
    GLMapManager.tileDownloadingAllowed = false;
    map!
      ..reloadTiles()
      ..mapGeoCenter = const GLMapGeoPoint(42.446, 19.271)
      ..mapZoom = 15
      ..mapPitch = 45
      ..altitudeScale = 0
      ..drawHillshades = false
      ..drawElevationLines = false
      ..drawSlopes = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    (await map!.captureState()).dispose();
    if (screenshots) {
      await binding.takeScreenshot(
        '${defaultTargetPlatform.name}-offline-terrain-flat',
      );
    }
    map!
      ..altitudeScale = 3
      ..drawHillshades = true
      ..drawElevationLines = true;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (screenshots) {
      await binding.takeScreenshot(
        '${defaultTargetPlatform.name}-offline-terrain',
      );
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    debugPrint('OFFLINE_DEMO_ROUTE_AND_TERRAIN_PASS');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
