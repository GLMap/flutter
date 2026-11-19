import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:glmap/glmap.dart';
import 'package:glmap_example/lifecycle_main.dart' as app;

import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native map, camera, overlay, navigation and repeated disposal', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    final screen = tester.state<app.LifecycleScreenState>(
      find.byType(app.LifecycleScreen),
    );
    Future<GLMapController> nativeMap() =>
        rendered(tester, () => screen.controller);

    final initial = await nativeMap();
    expect(initial.mapGeoCenter.lat, closeTo(49, 0.001));
    expect(initial.mapGeoCenter.lon, closeTo(16, 0.001));
    expect(initial.mapZoom, closeTo(5, 0.001));
    initial
      ..mapGeoCenter = const GLMapGeoPoint(48.2082, 16.3738)
      ..mapZoom = 6;
    expect(initial.mapGeoCenter.lat, closeTo(48.2082, 0.001));
    expect(initial.mapZoom, closeTo(6, 0.001));

    await tester.enterText(
      find.byKey(const Key('search-field')),
      'Overlay stays interactive',
    );
    expect(find.text('Overlay stays interactive'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('navigate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('back-to-map')));
    await tester.pumpAndSettle();
    expect((await nativeMap()).mapZoom, closeTo(6, 0.001));

    for (var cycle = 0; cycle < 10; cycle++) {
      final previous = screen.controller!;
      await tester.tap(find.byKey(const Key('toggle-map')));
      await tester.pumpAndSettle();
      expect(screen.controller, isNull);
      expect(() => previous.mapZoom, throwsDisposed);
      expect(previous.captureState, throwsDisposed);
      await tester.tap(find.byKey(const Key('toggle-map')));
      await tester.pumpAndSettle();
      expect((await nativeMap()).mapZoom, closeTo(5, 0.001));
    }
    expect(tester.takeException(), isNull);
  });
}
