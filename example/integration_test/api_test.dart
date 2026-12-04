import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:integration_test/integration_test.dart';

import 'support.dart';

/// Internal map units per logical pixel at [zoom].
double unitsPerPoint(double zoom) => GLMapPoint.max / (256 * math.pow(2, zoom));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final android = defaultTargetPlatform == TargetPlatform.android;

  testWidgets('camera values are read and written synchronously', (
    tester,
  ) async {
    final map = await pumpMap(tester);
    expect(map.mapZoom, closeTo(12, 1e-9));
    expect(map.mapGeoCenter.lat, closeTo(podgorica.lat, 1e-6));
    expect(map.mapGeoCenter.lon, closeTo(podgorica.lon, 1e-6));

    const vienna = GLMapGeoPoint(48.2082, 16.3738);
    map
      ..mapGeoCenter = vienna
      ..mapZoom = 9.5
      ..mapAngle = 30
      ..mapPitch = 20;
    expect(map.mapGeoCenter.lat, closeTo(vienna.lat, 1e-6));
    expect(map.mapZoom, 9.5);
    expect(map.mapScale, closeTo(math.pow(2, 9.5), 1e-6));
    expect(map.mapAngle, closeTo(30, 1e-4));
    expect(map.mapPitch, closeTo(20, 1e-4));
    final center = GLMapPoint.fromGeoPoint(vienna);
    expect(map.mapCenter.x, closeTo(center.x, 1e-3));
    expect(map.mapCenter.y, closeTo(center.y, 1e-3));

    map.mapCenter = GLMapPoint.fromGeoPoint(podgorica);
    expect(map.mapGeoCenter.lon, closeTo(podgorica.lon, 1e-6));
    map.mapScale = 1024;
    expect(map.mapZoom, closeTo(10, 1e-9));
    map
      ..mapAngle = 0
      ..mapPitch = 0;

    expect(map.mapOrigin, const Offset(0.5, 0.5));
    map.mapOrigin = const Offset(0.5, 0.25);
    expect(map.mapOrigin.dy, closeTo(0.25, 1e-6));
    map.mapOrigin = const Offset(0.5, 0.5);

    // The limit is a scale: 2 to the power of 15 stops the map at zoom 15.
    final limit = map.maxScale;
    map.maxScale = 32768;
    expect(map.maxScale, 32768);
    map.mapZoom = 18;
    await frames(tester);
    expect(map.mapZoom, closeTo(15, 1e-3));
    map
      ..maxScale = limit
      ..mapZoom = 10;
    await frames(tester);

    final size = tester.getSize(find.byType(GLMap));
    final middle = size.center(Offset.zero);
    final shown = map.makeDisplayPointFromMapPoint(map.mapCenter);
    expect((shown - middle).distance, lessThan(1.5));
    expect(
      (map.makeDisplayPointFromGeoPoint(map.mapGeoCenter) - middle).distance,
      lessThan(1.5),
    );
    final back = map.makeMapPointFromDisplayPoint(middle);
    final point = unitsPerPoint(map.mapZoom);
    expect(back.x, closeTo(map.mapCenter.x, point));
    expect(back.y, closeTo(map.mapCenter.y, point));
    final corner = map.makeGeoPointFromDisplayPoint(Offset.zero);
    expect(corner.lat, greaterThan(map.mapGeoCenter.lat));
    expect(corner.lon, lessThan(map.mapGeoCenter.lon));
    expect(map.makeInternalFromMeters(1000), greaterThan(0));

    final box = map.bbox;
    expect(box.contains(map.mapCenter), isTrue);
    final fitted = map.mapZoomForBBox(box, viewSize: size);
    expect(fitted, closeTo(map.mapZoom, 0.1));
    expect(map.mapZoomForBBox(box).isFinite, isTrue);
    final measure = Stopwatch()..start();
    var sum = 0.0;
    for (var n = 0; n < 1000; n++) {
      sum += map.mapZoom;
    }
    debugPrint('1000 mapZoom reads: ${measure.elapsedMicroseconds} us ($sum)');
  });

  testWidgets('state snapshots follow the rendered camera', (tester) async {
    final map = await pumpMap(tester, zoom: 11);
    final state = map.state!;
    expect(state.zoom, closeTo(11, 1e-6));
    expect(state.scale, closeTo(2048, 1e-3));
    expect(state.geoCenter.lat, closeTo(podgorica.lat, 1e-3));
    // The rendered center is aligned to the pixel grid.
    final point = unitsPerPoint(11);
    expect(state.center.x, closeTo(map.mapCenter.x, point));
    expect(state.angle, 0);
    expect(state.pitch, 0);
    expect(state.origin, const Offset(0.5, 0.5));
    final size = tester.getSize(find.byType(GLMap));
    final shown = state.makeDisplayPointFromMapPoint(state.center);
    expect((shown - size.center(Offset.zero)).distance, lessThan(1.5));
    final back = state.makeMapPointFromDisplayPoint(shown);
    expect(back.x, closeTo(state.center.x, point));
    state.dispose();
    state.dispose();
    expect(state.isDisposed, isTrue);
    expect(() => state.zoom, throwsDisposed);

    map.mapZoom = 13;
    final captured = await map.captureState();
    expect(captured.zoom, closeTo(13, 1e-6));
    // A snapshot does not follow later camera changes.
    map.mapZoom = 9;
    await frames(tester);
    expect(captured.zoom, closeTo(13, 1e-6));
    captured.dispose();
    final several = await Future.wait([
      for (var n = 0; n < 4; n++) map.captureState(),
    ]);
    for (final snapshot in several) {
      expect(snapshot.zoom, closeTo(9, 1e-6));
      snapshot.dispose();
    }
  });

  testWidgets('animate runs its block synchronously and animates the camera', (
    tester,
  ) async {
    final map = await pumpMap(tester, zoom: 10);
    final image = GLMapImage(3);
    final start = map.mapCenter;
    image.position = start;
    map.add(image);
    var ran = false;
    final target = GLMapPoint(start.x + 4000, start.y);
    final animation = map.animate((animation) {
      animation
        ..duration = 1.5
        ..transition = GLMapTransitionFunction.linear
        ..flyToMode = GLFlyToMode.disabled;
      expect(animation.duration, 1.5);
      expect(animation.transition, GLMapTransitionFunction.linear);
      expect(animation.flyToMode, GLFlyToMode.disabled);
      map
        ..mapZoom = 11
        ..mapCenter = target;
      image.position = target;
      ran = true;
    });
    expect(ran, isTrue);
    final zooms = <double>[];
    bool? finished;
    unawaited(animation.finished.then((value) => finished = value));
    final clock = Stopwatch()..start();
    // One more sample after the completion shows the final frame.
    for (var last = false; !last && clock.elapsed.inSeconds < 20;) {
      last = finished != null;
      final state = await map.captureState();
      zooms.add(state.zoom);
      state.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    debugPrint(
      'animated zooms: ${zooms.map((z) => z.toStringAsFixed(2)).toList()} finished: $finished',
    );
    expect(zooms.where((zoom) => zoom > 10.02 && zoom < 10.98), isNotEmpty);
    expect(zooms, orderedEquals([...zooms]..sort()));
    expect(zooms.last, closeTo(11, 1e-6));
    expect(map.mapZoom, closeTo(11, 1e-9));
    expect(map.mapCenter.x, closeTo(target.x, 1e-3));
    expect(image.position.x, closeTo(target.x, 1e-3));
    expect(finished, isTrue);
    animation.cancel();

    final interrupted = map.animate((animation) {
      animation.duration = 5;
      map.mapZoom = 14;
    });
    await frames(tester, 150);
    interrupted.cancel();
    expect(
      await interrupted.finished.timeout(const Duration(seconds: 5)),
      isFalse,
    );
    final cancelled = map.animate((animation) {
      animation.duration = 5;
      map.mapZoom = 8;
    });
    await frames(tester, 100);
    map.cancelMapAnimations();
    expect(
      await cancelled.finished.timeout(const Duration(seconds: 5)),
      isFalse,
    );

    expect(
      () => map.animate((animation) => throw StateError('inside')),
      throwsStateError,
    );
    expect(
      () => map.animate((animation) => map.animate((inner) {})),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    image.dispose();
  });

  testWidgets('events arrive on streams', (tester) async {
    final map = await pumpMap(tester, zoom: 12);
    final moves = <GLMapBBox>[];
    final subscription = map.onMapDidMove.listen(moves.add);
    final animation = map.animate((animation) {
      animation.duration = 0.2;
      map.mapZoom = 12.5;
    });
    await animation.finished.timeout(const Duration(seconds: 5));
    await frames(tester, 400);
    expect(moves, isNotEmpty);
    expect(moves.last.contains(map.mapCenter), isTrue);
    await subscription.cancel();
    final count = moves.length;
    map.mapZoom = 12;
    await frames(tester);
    expect(moves, hasLength(count));

    final tiles = <List<int>>[];
    final states = <GLMapTileState>[];
    final tileEvents = map.onVisibleTilesChanged.listen(tiles.add);
    final stateEvents = map.onCenterTileStateChanged.listen(states.add);
    map
      ..mapGeoCenter = const GLMapGeoPoint(42.29, 18.84)
      ..mapZoom = 13;
    await frames(tester, 1500);
    expect(tiles, isNotEmpty);
    expect(tiles.last, isNotEmpty);
    debugPrint('tile sets: ${tiles.length}, tile states: $states');
    await tileEvents.cancel();
    await stateEvents.cancel();

    // Flutter test gestures reach the native view only on Android.
    if (!android) return;
    final taps = <GLMapGestureEvent>[];
    final presses = <GLMapGestureEvent>[];
    final changes = <String>[];
    final subscriptions = [
      map.onTap.listen(taps.add),
      map.onLongPress.listen(presses.add),
      map.onCenterChangedByGesture.listen(
        (last) => changes.add('center $last'),
      ),
      map.onZoomChangedByGesture.listen((last) => changes.add('zoom $last')),
    ];
    final box = tester.getRect(find.byType(GLMap));
    final spot = box.center + const Offset(40, -30);
    await tester.tapAt(spot);
    await frames(tester, 800);
    expect(taps, hasLength(1));
    expect((taps.single.point - (spot - box.topLeft)).distance, lessThan(2));
    final geo = map.makeGeoPointFromDisplayPoint(taps.single.point);
    expect(taps.single.geoPoint.lat, closeTo(geo.lat, 1e-9));
    await tester.longPressAt(spot);
    await frames(tester, 600);
    expect(presses, hasLength(1));

    final before = map.mapCenter;
    await tester.dragFrom(box.center, const Offset(120, 0));
    await frames(tester, 800);
    expect(map.mapCenter.x, lessThan(before.x));
    expect(changes, contains('center false'));
    expect(changes.last, 'center true');

    map.isScrollEnabled = false;
    expect(map.isScrollEnabled, isFalse);
    final fixed = map.mapCenter;
    await tester.dragFrom(box.center, const Offset(-120, 0));
    await frames(tester, 600);
    expect(map.mapCenter.x, closeTo(fixed.x, 1e-3));
    map.isScrollEnabled = true;
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  });

  testWidgets('appearance, tile sources, gestures and frame capture', (
    tester,
  ) async {
    final map = await pumpMap(tester);
    final parser = GLMapStyleParser()..setOptions({'Theme': 'Dark'});
    final style = parser.parseFromResources();
    expect(parser.error, isNull);
    expect(style, isNotNull);
    map
      ..setStyle(style!)
      ..reloadTiles();
    style.dispose();
    parser.dispose();

    map.fontScale = 1.5;
    expect(map.fontScale, closeTo(1.5, 1e-6));
    map.fontScale = 1;
    for (final value in [true, false]) {
      map
        ..drawHillshades = value
        ..drawElevationLines = value
        ..drawSlopes = value;
      expect(map.drawHillshades, value);
      expect(map.drawElevationLines, value);
      expect(map.drawSlopes, value);
    }
    map.altitudeScale = 2;
    expect(map.altitudeScale, closeTo(2, 1e-6));
    map.altitudeScale = 1;
    map.visibleMapInsets = const EdgeInsets.only(bottom: 120);
    // Android keeps whole pixels.
    expect(map.visibleMapInsets.bottom, closeTo(120, 0.5));
    map.visibleMapInsets = EdgeInsets.zero;
    map.attributionPosition = GLMapPlacement.topRight;
    expect(map.attributionPosition, GLMapPlacement.topRight);
    map.enableClipping(map.bbox, minLevel: 8, maxLevel: 14);
    await frames(tester, 100);
    map.disableClipping();

    final locale = GLMapLocaleSettings(['de', 'native']);
    map
      ..localeSettings = locale
      ..reloadTiles();
    expect(map.localeSettings, same(locale));

    for (final flag in [false, true]) {
      map
        ..isScrollEnabled = flag
        ..isZoomEnabled = flag
        ..isRotateEnabled = flag
        ..isPitchEnabled = flag;
      expect([
        map.isScrollEnabled,
        map.isZoomEnabled,
        map.isRotateEnabled,
        map.isPitchEnabled,
      ], everyElement(flag));
    }

    expect(map.base, isA<GLMapVectorTileSource>());
    final raster =
        GLMapRasterTileSource(['https://tile.example.org/{z}/{x}/{y}.png'])
          ..validZoomMask = (1 << 20) - 1
          ..tileSize = 256
          ..overzoom = true
          ..opacity = 0.5
          ..attributionText = '© Example'
          ..tileRefreshTimeInterval = 3600;
    expect(raster.tileSize, 256);
    expect(raster.opacity, closeTo(0.5, 1e-6));
    expect(raster.validZoomMask, (1 << 20) - 1);
    expect(raster.overzoom, isTrue);
    expect(raster.attributionText, '© Example');
    expect(raster.tileRefreshTimeInterval, 3600);
    expect(raster.cacheSize, 0);
    final vector = GLMapVectorTileSource();
    map.overlays = [raster];
    expect(map.overlays.single, same(raster));
    await frames(tester, 200);
    map.overlays = [];
    map.base = raster;
    expect(map.base, same(raster));
    await frames(tester, 200);
    map.base = vector;
    map.reloadTiles();
    await frames(tester, 600);
    raster.dispose();
    expect(() => raster.tileSize, throwsDisposed);

    expect(map.actualFps, greaterThanOrEqualTo(0));
    final frame = await map.captureFrame().timeout(const Duration(seconds: 10));
    expect(frame, isNotNull);
    final size = tester.getSize(find.byType(GLMap));
    expect(frame!.width, closeTo(size.width, 1.5));
    expect(frame.height, closeTo(size.height, 1.5));
    final png = frame.toPng();
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    expect(png.length, greaterThan(10000));
    frame.dispose();
    locale.dispose();
    vector.dispose();
  });

  testWidgets('two maps are independent and disposal settles pending calls', (
    tester,
  ) async {
    await initializeSdk();
    GLMapController? first, second;
    Widget app({required bool both}) => MaterialApp(
      home: Column(
        children: [
          if (both)
            Expanded(
              key: const ValueKey('first'),
              child: GLMap(
                initialCenter: podgorica,
                initialZoom: 8,
                onCreated: (value) => first = value,
              ),
            ),
          Expanded(
            key: const ValueKey('second'),
            child: GLMap(
              initialCenter: podgorica,
              initialZoom: 12,
              onCreated: (value) => second = value,
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(app(both: true));
    final one = await rendered(tester, () => first);
    final two = await rendered(tester, () => second);
    expect(one.viewId, isNot(two.viewId));
    one.mapZoom = 7;
    expect(two.mapZoom, closeTo(12, 1e-9));

    final image = GLMapImage(2)..position = one.mapCenter;
    one.add(image);
    final pending = one.captureState();
    final running = one.animate((animation) {
      animation.duration = 30;
      one.mapZoom = 9;
    });
    // The capture either made it into a frame or is settled by the disposal.
    final settled = pending.then<Object>((state) {
      state.dispose();
      return 'captured';
    }, onError: (Object error) => error);
    await tester.pumpWidget(app(both: false));
    final outcome = await settled.timeout(const Duration(seconds: 5));
    if (outcome != 'captured') {
      expect((outcome as GLMapException).kind, GLMapErrorKind.disposed);
    }
    expect(await running.finished, isFalse);
    expect(() => one.mapZoom, throwsDisposed);
    expect(() => one.mapZoom = 3, throwsDisposed);
    expect(one.captureState, throwsDisposed);
    expect(() => one.add(image), throwsDisposed);

    // An object of a removed map can go to another one.
    two.add(image);
    image.position = two.mapCenter;
    await frames(tester);
    expect(two.mapZoom, closeTo(12, 1e-9));
    final state = await two.captureState();
    expect(state.zoom, closeTo(12, 1e-6));
    state.dispose();
    image.dispose();
    image.dispose();
    expect(() => image.position, throwsDisposed);

    for (var cycle = 0; cycle < 5; cycle++) {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
      first = second = null;
      await tester.pumpWidget(app(both: true));
      await rendered(tester, () => second);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
