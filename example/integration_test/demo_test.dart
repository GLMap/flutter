import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:glsearch/glsearch.dart';
import 'package:glroute/glroute.dart';
import 'package:integration_test/integration_test.dart';

import 'package:glmap_example/main.dart' as demo;
import 'package:glmap_example/demo/common.dart';
import 'package:glmap_example/demo/routing_examples.dart';

import 'support.dart' show rendered;

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(LinearProgressIndicator).evaluate().isEmpty && i > 5) {
      return;
    }
  }
  throw TestFailure('Example is still busy after 10 seconds');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('bundled data, offline search, route builder and tracker', (
    tester,
  ) async {
    GLMapManager.initialize(const String.fromEnvironment('GLMAP_API_KEY'));
    GLMapManager.addAssetDataSet(GLMapInfoDataSet.map, 'assets/Montenegro.vm');
    final locale = GLMapLocaleSettings(['en', 'native']);
    final found = await GLSearchRequest(
      GLSearchRequestType.search,
      'Podgorica',
      center: podgorica,
      locales: locale.localesOrder,
    ).startOffline().timeout(const Duration(seconds: 20));
    final names = [
      for (var n = 0; n < found.length; n++)
        found[n].localizedName(locale)?.asString() ?? '',
    ];
    expect(names, isNotEmpty);
    expect(
      names.any((name) => name.toLowerCase().contains('podgorica')),
      isTrue,
    );
    found.dispose();
    locale.dispose();
    // Cancellation may race successful completion, but must always settle.
    final obsolete = GLSearchRequest(
      GLSearchRequestType.autocomplete,
      'restaurant',
      center: podgorica,
    );
    final outcome = obsolete.startOffline().then<Object>(
      (value) => value,
      onError: (Object e) => e,
    );
    obsolete.cancel();
    final settled = await outcome.timeout(const Duration(seconds: 10));
    expect(
      settled,
      anyOf(
        isA<GLMapVectorObjectList>(),
        isA<GLMapException>().having((e) => e.isCancelled, 'cancelled', true),
      ),
    );
    if (settled is GLMapVectorObjectList) settled.dispose();
    final request = GLRouteRequest()
      ..addPoint(GLRoutePoint(sampleLine.first))
      ..addPoint(GLRoutePoint(sampleLine.last));
    final routeOutcome = request
        .startOffline(await rootBundle.loadString('assets/valhalla.json'))
        .then<Object>((value) => value, onError: (Object e) => e);
    request.cancel();
    final cancelled = await routeOutcome.timeout(const Duration(seconds: 10));
    expect(
      cancelled,
      isA<GLMapException>().having((e) => e.isCancelled, 'cancelled', true),
    );
    request.dispose();
    final route = buildSampleRoute();
    final distance = route.length;
    expect(distance, greaterThan(1000));
    expect(route.duration, closeTo(260, 1));
    expect(route.points().length, greaterThanOrEqualTo(10));
    final tracker = GLRouteTracker(route);
    // Progress and what is left of the route at a position.
    (double, double) at(GLMapGeoPoint point) {
      tracker.updateLocation(point);
      expect(tracker.onRoute, isTrue);
      return (tracker.progressIndex, tracker.remainingDistance);
    }

    final start = at(sampleLine.first);
    final middle = at(sampleLine[2]);
    final finish = at(sampleLine.last);
    expect(middle.$1, greaterThan(start.$1));
    expect(finish.$2, lessThan(start.$2));
    expect(finish.$2, lessThan(10));
    tracker.dispose();
    route.dispose();
    expect(
      () => route.length,
      throwsA(
        isA<GLMapException>().having(
          (e) => e.kind,
          'kind',
          GLMapErrorKind.disposed,
        ),
      ),
    );
    debugPrint(
      'DEMO_SERVICES_PASS places=${names.length}, distance=$distance, progress=${start.$1}/${middle.$1}/${finish.$1}',
    );
  });

  testWidgets('native vector hit testing follows the input order', (
    tester,
  ) async {
    GLMapManager.initialize('');
    GLMapController? map;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GLMap(onCreated: (value) => map = value)),
      ),
    );
    final current = await rendered(tester, () => map);
    final layer = GLMapVectorLayer();
    current.add(layer);
    final style = GLMapVectorCascadeStyle.createStyle(
      'area{fill-color:#2764E180;}',
    );
    Map<String, Object> feature(String name) => {
      'type': 'Feature',
      'properties': {'name': name},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [19.25, 42.43],
            [19.27, 42.43],
            [19.27, 42.44],
            [19.25, 42.44],
            [19.25, 42.43],
          ],
        ],
      },
    };
    final tap = GLMapPoint.fromGeoPoint(podgorica);
    // Both polygons contain the tap. Input order must choose the same hit on iOS and Android.
    for (final names in [
      ['First block', 'Second block'],
      ['Second block', 'First block'],
    ]) {
      final objects = GLMapVectorObject.createFromGeoJSON(
        jsonEncode({
          'type': 'FeatureCollection',
          'features': names.map(feature).toList(),
        }),
      );
      expect(
        await layer.setVectorObjects(objects, style),
        GLMapDrawObjectUpdateResult.ready,
      );
      final state = current.state!;
      String? hit;
      for (var i = 0; i < objects.length && hit == null; i++) {
        final object = objects[i];
        if (state.findNearestPointNearObject(tap, object, 12) != null) {
          hit = object.valueForKey('name')!.asString();
        }
        object.dispose();
      }
      state.dispose();
      expect(hit, names.first);
      objects.dispose();
    }
    layer.dispose();
    style.dispose();
    expect(
      () => layer.hidden,
      throwsA(
        isA<GLMapException>().having(
          (e) => e.kind,
          'kind',
          GLMapErrorKind.disposed,
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'draw objects own their updates and reject use after disposal or unmount',
    (tester) async {
      GLMapManager.initialize('');
      GLMapController? map;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: GLMap(onCreated: (value) => map = value)),
        ),
      );
      final current = await rendered(tester, () => map);
      final disposed = throwsA(
        isA<GLMapException>().having(
          (e) => e.kind,
          'kind',
          GLMapErrorKind.disposed,
        ),
      );
      final pin = await pinImage();
      final image = centeredImage(pin)
        ..position = GLMapPoint.fromGeoPoint(podgorica);
      final second = centeredImage(pin)
        ..position = GLMapPoint.fromGeoPoint(sampleLine.first);
      final style = GLMapVectorStyle.createStyle('{width:7pt;}');
      final data = GLMapTrackData.fromGeoPoints(
        Float64List.fromList([
          for (final point in sampleLine) ...[point.lat, point.lon],
        ]),
      );
      final track = GLMapTrack(4)..setData(data, style);
      current
        ..add(image)
        ..add(second)
        ..add(track);
      image.dispose();
      image.dispose();
      expect(() => image.setImage(pin), disposed);
      // Releasing one image must leave another independent object usable.
      second.position = GLMapPoint.fromGeoPoint(sampleLine.last);
      track.dispose();
      expect(() => track.setData(data, style), disposed);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(() => current.add(second), disposed);
      // The object outlives the removed map.
      second.position = GLMapPoint.fromGeoPoint(podgorica);
      for (final GLNativeObject object in [second, data, style, pin]) {
        object.dispose();
      }
    },
  );

  testWidgets('all 20 examples open, perform their offline actions and close', (
    tester,
  ) async {
    await tester.pumpWidget(const demo.DemoApp());
    await tester.pumpAndSettle();
    const screenshots = bool.fromEnvironment('DEMO_SCREENSHOTS');
    if (screenshots) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await binding.convertFlutterSurfaceToImage();
        await tester.pumpAndSettle();
      }
      await binding.takeScreenshot('${defaultTargetPlatform.name}-catalog');
    }
    final actions = <String, List<String>>{
      'Online Map': ['OSM Raster', 'GLMap Vector'],
      'Dark Theme': ['Use light theme', 'Use dark theme'],
      'Fly To': ['Fly to Kotor', 'Fly to Podgorica'],
      'Zoom to BBox': ['Fit Podgorica', 'Fit Montenegro', 'Read camera'],
      'Image': ['Reset pin'],
      'Image Group': ['Reset group'],
      'Balloon': ['Show first landmark'],
      'Lines & Polygons': ['Change style'],
      'GeoJSON': ['Remove layer', 'Load GeoJSON'],
      'User Location': ['Next sample', 'Stop'],
      'GPS Track': ['Next sample', 'Next sample', 'Next sample', 'Stop'],
      'Turn-by-Turn Navigation': [
        'Next position',
        'Next position',
        'Next position',
        'Sample route',
      ],
    };
    for (final entry in demo.demos) {
      await tester.tap(find.byType(TextField).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(find.byType(TextField).first, entry.title);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(entry.title)));
      await settle(tester);
      expect(find.text(entry.title), findsWidgets);
      for (final action in actions[entry.title] ?? <String>[]) {
        final button = find.text(action);
        expect(button, findsOneWidget, reason: '${entry.title}: $action');
        await tester.tap(button);
        await settle(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.title}: $action',
        );
      }
      if (entry.title == 'Search') {
        expect(find.textContaining('results · offline'), findsOneWidget);
      }
      if (entry.title == 'Turn-by-Turn Navigation') {
        expect(find.textContaining('Sample route ·'), findsOneWidget);
      }
      if (screenshots &&
          [
            'Dark Theme',
            'Markers & Clustering',
            'Balloon',
            'Track Arrows',
            'Lines & Polygons',
            'GeoJSON',
            'Search',
            'Turn-by-Turn Navigation',
          ].contains(entry.title)) {
        await tester.pump(const Duration(seconds: 1));
        await binding.takeScreenshot(
          '${defaultTargetPlatform.name}-${entry.title.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-')}',
        );
      }
      debugPrint('DEMO_SCREEN_PASS ${entry.title}');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: entry.title);
    }
  });
}
