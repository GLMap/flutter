import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glsearch/glsearch.dart';
import 'package:glroute/glroute.dart';
import 'package:integration_test/integration_test.dart';

import 'package:glmap_example/demo/area_downloads.dart';
import 'package:glmap_example/demo/common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    const key = String.fromEnvironment('GLMAP_API_KEY');
    if (key.isEmpty) {
      throw TestFailure(
        'Provide the ignored config/local.json with --dart-define-from-file',
      );
    }
    GLMapManager.initialize(key);
  });

  testWidgets('authenticated online search and road routes', (tester) async {
    final locale = GLMapLocaleSettings(['en', 'native']);
    final request = GLSearchRequest(
      GLSearchRequestType.search,
      'Podgorica',
      center: podgorica,
      locales: locale.localesOrder,
    );
    try {
      final places = await request.startOnline().timeout(
        const Duration(seconds: 60),
      );
      final names = [
        for (var n = 0; n < places.length; n++)
          places[n].localizedName(locale)?.asString() ?? '',
      ];
      expect(
        names.any((name) => name.toLowerCase().contains('podgorica')),
        isTrue,
      );
      debugPrint('ONLINE_SEARCH_PASS results=${names.length}');
      places.dispose();
    } finally {
      request.cancel();
      locale.dispose();
    }
    for (final mode in [
      GLRouteMode.auto,
      GLRouteMode.bicycle,
      GLRouteMode.pedestrian,
    ]) {
      final request = GLRouteRequest()
        ..addPoint(GLRoutePoint(sampleLine.first))
        ..addPoint(GLRoutePoint(sampleLine.last))
        ..setModeWithDefaultOptions(mode);
      GLRoute? route;
      try {
        route = await request.startOnline().timeout(
          const Duration(seconds: 60),
        );
        expect(route.length, inExclusiveRange(1000, 20000));
        expect(route.duration, greaterThan(0));
        final points = route.points();
        expect(points.length, greaterThan(10));
        final tracker = GLRouteTracker(route);
        tracker.updateLocation(GLMapPoint(points[0], points[1]).toGeoPoint());
        expect(tracker.onRoute, isTrue);
        tracker.dispose();
        debugPrint(
          'ONLINE_ROUTE_PASS mode=${mode.name} distance=${route.length} seconds=${route.duration} points=${points.length ~/ 2}',
        );
      } finally {
        request.dispose();
        route?.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('authenticated region catalog', (tester) async {
    await GLMapManager.updateMapList().timeout(const Duration(seconds: 60));
    final roots = GLMapManager.maps;
    expect(roots, isNotEmpty);
    debugPrint('ONLINE_CATALOG_PASS roots=${roots.length}');
    final collection = roots.firstWhere((map) => map.isCollection);
    expect(collection.subMaps, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('area cancellation settles without accepting an empty file', (
    tester,
  ) async {
    // Distinct bounds force a fresh network task even after previous runs.
    final delta = DateTime.now().microsecondsSinceEpoch % 1000000 / 1e12;
    final events = <AreaProgress>[];
    final request = AreaDownload(
      GeoBounds(south: 42.42, west: 19.24 + delta, north: 42.45, east: 19.28),
      dataSets: {GLMapInfoDataSet.map},
    );
    final subscription = request.progress.listen(events.add);
    final outcome = request.result.then<Object?>(
      (_) => null,
      onError: (Object e) => e,
    );
    try {
      request.cancel();
      final value = await outcome.timeout(const Duration(seconds: 30));
      expect(value, anyOf(isNull, isA<GLMapException>()));
      await tester.pump(const Duration(milliseconds: 100));
      if (value == null) {
        expect(
          events.any((e) => e.finished && e.downloaded > 0),
          isTrue,
          reason:
              'Successful completion must not register an empty cancelled file',
        );
      }
      debugPrint(
        'AREA_CANCEL_SETTLED ${value == null ? 'completed-before-cancel' : 'cancelled'}',
      );
    } finally {
      await subscription.cancel();
    }
  });

  testWidgets('area download, offline search and road route', (tester) async {
    final events = <AreaProgress>[];
    final request = AreaDownload(townBounds);
    final subscription = request.progress.listen(events.add);
    try {
      await request.result.timeout(const Duration(minutes: 3));
      await tester.pump(const Duration(milliseconds: 100));
      expect(events.where((e) => e.downloaded > 0), isNotEmpty);
      for (final kind in GLMapInfoDataSet.values) {
        expect(
          events.any((e) => e.dataSet == kind && e.finished && e.error == null),
          isTrue,
          reason: kind.name,
        );
        final totals = events
            .where((e) => e.dataSet == kind)
            .map((e) => e.total);
        expect(totals.any((bytes) => bytes > 0), isTrue, reason: kind.name);
        // Reuse of an existing file emits only the finished event.
        final progressEvents = events
            .where((e) => e.dataSet == kind && !e.finished)
            .length;
        debugPrint(
          'AREA_DOWNLOAD_PASS dataset=${kind.name} bytes=${totals.fold<int>(0, (a, b) => a > b ? a : b)} progressEvents=$progressEvents',
        );
      }
    } finally {
      request.cancel();
      await subscription.cancel();
    }
    // A second call must reuse all three completed files without EEXIST.
    await AreaDownload(townBounds).result.timeout(const Duration(seconds: 10));
    final places = await GLSearchRequest(
      GLSearchRequestType.search,
      'Podgorica',
      center: podgorica,
    ).startOffline().timeout(const Duration(seconds: 30));
    final found = places.length;
    places.dispose();
    expect(found, greaterThan(0));
    final pending = GLRouteRequest()
      ..addPoint(GLRoutePoint(sampleLine.first))
      ..addPoint(GLRoutePoint(sampleLine.last));
    GLRoute? route;
    try {
      route = await pending
          .startOffline(await rootBundle.loadString('assets/valhalla.json'))
          .timeout(const Duration(seconds: 60));
      expect(route.length, inExclusiveRange(1000, 20000));
      debugPrint(
        'DOWNLOADED_OFFLINE_PASS places=$found distance=${route.length} points=${route.points().length ~/ 2}',
      );
    } finally {
      pending.dispose();
      route?.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('regional map download, progress, state and deletion', (
    tester,
  ) async {
    const dataSets = {GLMapInfoDataSet.map};
    final locale = GLMapLocaleSettings(['en', 'native']);
    final region = GLMapManager.maps.firstWhere(
      (map) => map.localizedName(locale) == 'Monaco',
    );
    // Never delete data already present before this test.
    if (region.hasState(GLMapInfoState.downloaded, dataSets)) {
      throw TestFailure(
        'Monaco already downloaded; choose a clean test region',
      );
    }
    final done = Completer<void>();
    var progress = 0;
    bool own(GLMapDownloadTask task) =>
        task.map == region && task.dataSet == GLMapInfoDataSet.map;
    final subscriptions = [
      GLMapManager.downloadProgress.listen((task) {
        if (own(task) && task.downloaded > progress) progress = task.downloaded;
      }),
      GLMapManager.downloadFinished.listen((task) {
        if (!own(task) || done.isCompleted) return;
        final error = task.error;
        error == null ? done.complete() : done.completeError(error);
      }),
    ];
    try {
      GLMapManager.downloadDataSets(region, dataSets);
      await done.future.timeout(const Duration(minutes: 3));
      expect(region.hasState(GLMapInfoState.downloaded, dataSets), isTrue);
      final bytes = region.sizeOnDisk(dataSets);
      expect(bytes, greaterThan(0));
      expect(progress, greaterThan(0));
      debugPrint(
        'REGION_DOWNLOAD_PASS name=Monaco bytes=$bytes progress=$progress',
      );
    } finally {
      for (final task in GLMapManager.downloadTasks(region.mapID, dataSets)) {
        task.cancel();
      }
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      GLMapManager.deleteDataSets(region, dataSets);
    }
    expect(region.hasState(GLMapInfoState.downloaded, dataSets), isFalse);
    debugPrint('REGION_DELETE_PASS name=Monaco');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
