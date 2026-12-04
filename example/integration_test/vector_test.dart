import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:integration_test/integration_test.dart';

import 'support.dart';

final throwsInvalid = throwsGLMap(GLMapErrorKind.invalidArgument);

String features(List<GLMapGeoPoint> points) => jsonEncode({
  'type': 'FeatureCollection',
  'features': [
    for (final (index, point) in points.indexed)
      {
        'type': 'Feature',
        'properties': {'name': 'Place ${index + 1}', 'kind': 'cafe'},
        'geometry': {
          'type': 'Point',
          'coordinates': [point.lon, point.lat],
        },
      },
  ],
});

Future<GLMapBitmap> square(Color color, {int pixels = 48, double scale = 2}) {
  final rgba = Uint8List(pixels * pixels * 4);
  final argb = color.toARGB32();
  for (var n = 0; n < rgba.length; n += 4) {
    rgba[n] = (argb >> 16) & 0xFF;
    rgba[n + 1] = (argb >> 8) & 0xFF;
    rgba[n + 2] = argb & 0xFF;
    rgba[n + 3] = 0xFF;
  }
  return Future.value(GLMapBitmap.fromRgba(rgba, pixels, pixels, scale: scale));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const points = [
    GLMapGeoPoint(42.4341, 19.26),
    GLMapGeoPoint(42.4441, 19.27),
    GLMapGeoPoint(42.4241, 19.25),
  ];

  testWidgets('value types convert and measure through the SDK', (
    tester,
  ) async {
    await initializeSdk();
    final point = GLMapPoint.fromGeoPoint(podgorica);
    expect(point.x, inExclusiveRange(0, GLMapPoint.max));
    expect(point.y, inExclusiveRange(0, GLMapPoint.max));
    final back = point.toGeoPoint();
    expect(back.lat, closeTo(podgorica.lat, 1e-7));
    expect(back.lon, closeTo(podgorica.lon, 1e-7));
    expect(podgorica.toMapPoint(), point);
    expect(GLMapGeoPoint.fromMapPoint(point), back);

    const kotor = GLMapGeoPoint(42.4247, 18.7712);
    expect(podgorica.distance(kotor), closeTo(40200, 300));
    expect(podgorica.distance(podgorica), 0);
    final bearing = podgorica.bearingAngle(kotor);
    expect(bearing % 360, closeTo(268.6, 1));

    var box = GLMapBBox.empty;
    expect(box.isEmpty, isTrue);
    box = box.addPoint(point);
    expect(box.origin, point);
    expect(box.size, GLMapPoint.zero);
    final other = kotor.toMapPoint();
    box = box.addPoint(other);
    expect(box.contains(point) && box.contains(other), isTrue);
    expect(box.center.x, closeTo((point.x + other.x) / 2, 1e-6));
    expect(box.contains(GLMapPoint(point.x + 10, point.y)), isFalse);
    expect(box.intersects(GLMapBBox(point, const GLMapPoint(5, 5))), isTrue);
    expect(
      box.intersects(
        GLMapBBox(GLMapPoint(point.x + 10, point.y), GLMapPoint.zero),
      ),
      isFalse,
    );
    expect(GLMapBBox.fromPoints([point, other]), box);
  });

  testWidgets('vector objects carry geometry and tags', (tester) async {
    await initializeSdk();
    final list = GLMapVectorObject.createFromGeoJSON(features(points));
    expect(list.length, 3);
    final first = list[0];
    expect(first.type, GLMapVectorObjectType.point);
    expect(first.point.toGeoPoint().lat, closeTo(points[0].lat, 1e-6));
    expect(first.valueForKey('name')!.asString(), 'Place 1');
    expect(first.valueForKey('missing'), isNull);
    expect(first.valuesForKey('kind').single.asString(), 'cafe');
    first.setValueForKey('level', '3');
    expect(first.valueForKey('level')!.asString(), '3');
    expect(first.valueForKey('level')!.asFloat(), 3);
    first.setValueForKey('level', null);
    expect(first.valueForKey('level'), isNull);
    // The copy takes the tags as they are now.
    final tagged = GLMapVectorObject.createGeoPoint(points[1])
      ..setValueForKey('own', 'yes')
      ..copyProperties(first);
    expect(tagged.valueForKey('name')!.asString(), 'Place 1');
    expect(tagged.valueForKey('kind')!.asString(), 'cafe');
    expect(tagged.valueForKey('own'), isNull);
    tagged.setValueForKey('name', 'Copy');
    expect(first.valueForKey('name')!.asString(), 'Place 1');
    expect(tagged.point.toGeoPoint().lat, closeTo(points[1].lat, 1e-6));
    expect(jsonDecode(first.asGeoJSON()), isA<Map<String, dynamic>>());
    expect(first.asGeoJSON(), contains('Place 1'));
    // Two wrappers of one native object are equal.
    final again = list[0];
    expect(again, first);
    expect(again.hashCode, first.hashCode);
    expect(list[1], isNot(first));
    expect(list.bbox.contains(first.point), isTrue);
    expect(() => list[3], throwsRangeError);

    list.setObjectTag(1, 'name', 'Renamed');
    expect(list[1].valueForKey('name')!.asString(), 'Renamed');
    list.addPoint(const GLMapGeoPoint(42.5, 19.3));
    expect(list.length, 4);
    expect(list[3].point.toGeoPoint().lat, closeTo(42.5, 1e-6));
    list.addPoint(const GLMapGeoPoint(42.6, 19.4), index: 0);
    expect(list[0].point.toGeoPoint().lat, closeTo(42.6, 1e-6));
    list.removeAt(0);
    expect(list[0], first);
    final extra = GLMapVectorObject.createGeoPoint(const GLMapGeoPoint(42, 19));
    list
      ..insert(1, extra)
      ..add(extra);
    expect(list.length, 6);
    expect(list[1], extra);
    expect(list[5], extra);

    expect(
      () => GLMapVectorObject.createFromGeoJSON('{"type":'),
      throwsInvalid,
    );

    final line = GLMapVectorObject.createGeoLine(points);
    expect(line.type, GLMapVectorObjectType.line);
    expect(line.lineCount, 1);
    expect(line.pointCount, 3);
    expect(line.rangeOfPointsForLine(0), (start: 0, count: 3));
    final packed = line.points();
    expect(packed, hasLength(6));
    final second = GLMapPoint(packed[2], packed[3]).toGeoPoint();
    expect(second.lat, closeTo(points[1].lat, 1e-5));
    expect(line.points(1, 1), [packed[2], packed[3]]);
    expect(() => line.rangeOfPointsForLine(1), throwsRangeError);
    expect(line.bbox.contains(points[2].toMapPoint()), isTrue);

    final mapLine = GLMapVectorObject.createLine([
      for (final point in points) point.toMapPoint(),
    ]);
    expect(mapLine.points(), hasLength(6));
    expect(mapLine.points()[0], closeTo(packed[0], 1));

    final polygon = GLMapVectorObject.createGeoPolygon(const [
      [
        GLMapGeoPoint(42.42, 19.25),
        GLMapGeoPoint(42.42, 19.28),
        GLMapGeoPoint(42.45, 19.28),
        GLMapGeoPoint(42.45, 19.25),
        GLMapGeoPoint(42.42, 19.25),
      ],
    ]);
    expect(polygon.type, GLMapVectorObjectType.polygon);
    debugPrint(
      'polygon: ${polygon.pointCount} points, ${polygon.lineCount} lines, ${polygon.polygonCount} polygons',
    );
    expect(polygon.lineCount, 1);
    expect(polygon.pointCount, greaterThanOrEqualTo(4));

    final builder = GeometryBuilder()..beginLine();
    for (final point in points) {
      builder.addGeoPoint(point);
    }
    final built = builder.build()!;
    expect(built.pointCount, 3);
    builder
      ..clear()
      ..addPackedGeoLine(Float64List.fromList([42.1, 19.1, 42.2, 19.2]));
    expect(builder.build()!.pointCount, 2);
    expect(
      () => builder.addPackedLine(Float64List.fromList([1, 2, 3])),
      throwsInvalid,
    );
    builder.dispose();
    expect(builder.build, throwsDisposed);

    for (final object in [
      first,
      again,
      tagged,
      extra,
      line,
      mapLine,
      polygon,
      built,
    ]) {
      object.dispose();
    }
    list.dispose();
    list.dispose();
    expect(() => list.length, throwsDisposed);
  });

  testWidgets('track data, styles, style parser and locale settings', (
    tester,
  ) async {
    await initializeSdk();
    final latLon = Float64List.fromList([
      for (final point in points) ...[point.lat, point.lon],
    ]);
    final track = GLMapTrackData.fromGeoPoints(
      latLon,
      color: const Color(0xFF2764E1),
    );
    double units(GLMapGeoPoint from, GLMapGeoPoint to) {
      final a = from.toMapPoint(), b = to.toMapPoint();
      return Offset(a.x - b.x, a.y - b.y).distance;
    }

    // The length is in internal map units, the distance along the line in metres.
    final expected = units(points[0], points[1]) + units(points[1], points[2]);
    expect(track.length, closeTo(expected, expected * 0.01));
    // Track points are stored as whole map units.
    final box = GLMapBBox.fromPoints(points.map((point) => point.toMapPoint()));
    expect(track.bbox.origin.x, closeTo(box.origin.x, 1));
    expect(track.bbox.origin.y, closeTo(box.origin.y, 1));
    expect(track.bbox.size.x, closeTo(box.size.x, 2));
    expect(track.bbox.size.y, closeTo(box.size.y, 2));
    final middle = track.pointAtLineDistance(points[0].distance(points[1]));
    expect(middle.toGeoPoint().lat, closeTo(points[1].lat, 1e-4));
    final longer = track.copyAndAddPoint(
      const GLMapGeoPoint(42.5, 19.3).toMapPoint(),
      const Color(0xFFFF0000),
    );
    expect(longer.length, greaterThan(track.length));
    expect(track.length, closeTo(expected, expected * 0.01));
    final mapTrack = GLMapTrackData.fromPoints(
      Float64List.fromList([
        for (final point in points) ...[
          point.toMapPoint().x,
          point.toMapPoint().y,
        ],
      ]),
      colors: Uint32List.fromList([0xFFFF0000, 0xFF00FF00, 0xFF0000FF]),
    );
    expect(mapTrack.length, closeTo(expected, expected * 0.01));
    expect(
      () => GLMapTrackData.fromPoints(latLon, colors: Uint32List(1)),
      throwsInvalid,
    );

    // A NaN pair starts a new segment; the gap between segments has no length.
    // Coordinates are multiples of 1024, which every platform stores exactly.
    final start = points[0].toMapPoint();
    final x = (start.x / 1024).roundToDouble() * 1024;
    final y = (start.y / 1024).roundToDouble() * 1024;
    final split = GLMapTrackData.fromPoints(
      Float64List.fromList([
        ...[x, y, x + 1024, y],
        ...[double.nan, double.nan],
        ...[x + 1024, y + 1024, x + 1024, y + 3072],
      ]),
      colors: Uint32List(5)..fillRange(0, 5, 0xFF2764E1),
    );
    expect(split.length, closeTo(3072, 1e-6));
    final geoSplit = GLMapTrackData.fromGeoPoints(
      Float64List.fromList([
        ...[points[0].lat, points[0].lon, points[1].lat, points[1].lon],
        ...[double.nan, double.nan],
        ...[points[2].lat, points[2].lon, points[0].lat, points[0].lon],
      ]),
    );
    final parts = units(points[0], points[1]) + units(points[2], points[0]);
    expect(geoSplit.length, closeTo(parts, parts * 0.01));

    // One sample on each segment; the third location is past the end.
    final samples = split.sample(Float64List.fromList([256, 2048, 3072]));
    expect(samples, hasLength(8));
    for (final (index, value) in [
      ...[x + 256, y, 1.0, 0.0],
      ...[x + 1024, y + 2048, 0.0, 1.0],
    ].indexed) {
      expect(samples[index], closeTo(value, 1e-6), reason: 'value $index');
    }
    expect(split.sample(Float64List(0)), isEmpty);
    for (final data in [track, longer, mapTrack, split, geoSplit]) {
      data.dispose();
    }
    expect(() => split.sample(Float64List(1)), throwsDisposed);

    final style = GLMapVectorStyle.createStyle('{width:4pt;color:red;}');
    expect(style.isDisposed, isFalse);
    style.dispose();
    expect(() => GLMapVectorStyle.createStyle('{width:'), throwsInvalid);
    final cascade = GLMapVectorCascadeStyle.createStyle(
      'line{width:4pt;color:red;}',
    );
    cascade.dispose();
    expect(
      () => GLMapVectorCascadeStyle.createStyle('line{width:'),
      throwsInvalid,
    );

    final parser = GLMapStyleParser()..setOptions({'Theme': 'Dark'});
    final parsed = parser.parseFromResources();
    expect(parser.error, isNull);
    expect(parsed, isNotNull);
    parsed!.dispose();
    parser.dispose();
    final assets = GLMapStyleParser(const [
      GLMapResourceLocation.asset('assets'),
    ]);
    // The example assets have no Style.mapcss.
    expect(assets.parseFromResources(), isNull);
    debugPrint('missing style error: ${assets.error}');
    assets.dispose();
    final broken = GLMapStyleParser(const []);
    if (broken.parseNextString('line{width:')) expect(broken.finish(), isNull);
    expect(broken.error!.kind, GLMapErrorKind.invalidArgument);
    broken.dispose();
    final manual = GLMapStyleParser(const []);
    expect(manual.parseNextString('area{fill-color:#00FF0080;}'), isTrue);
    final finished = manual.finish();
    expect(finished, isNotNull);
    finished!.dispose();
    manual.dispose();
    expect(manual.parseFromResources, throwsDisposed);

    final languages = GLMapLocaleSettings.supportedLocales;
    debugPrint('valid languages: ${languages.toList()..sort()}');
    expect(languages, containsAll(['en', 'de']));
    final locale = GLMapLocaleSettings([
      'de',
      'en',
      'native',
    ], unitSystem: GLUnitSystem.imperial);
    expect(locale.localesOrder, ['de', 'en', 'native']);
    expect(locale.unitSystem, GLUnitSystem.imperial);
    final named = GLMapVectorObject.createFromGeoJSON(
      '{"type":"Feature","properties":{"name":"Wien","name:en":"Vienna","name:de":"Wien DE"},'
      '"geometry":{"type":"Point","coordinates":[16.37,48.2]}}',
    );
    final object = named[0];
    expect(object.localizedName(locale)!.asString(), 'Wien DE');
    final english = GLMapLocaleSettings(['en']);
    expect(object.localizedName(english)!.asString(), 'Vienna');
    for (final native in [object, named, locale, english]) {
      native.dispose();
    }
  });

  testWidgets('bitmaps come from pixels, encoded bytes, images and SVG', (
    tester,
  ) async {
    await initializeSdk();
    final bitmap = await square(const Color(0xFFFF8000));
    expect(bitmap.width, 24);
    expect(bitmap.height, 24);
    final png = bitmap.toPng();
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    final decoded = GLMapBitmap.decode(png, scale: bitmap.scale);
    expect(decoded.width, closeTo(bitmap.width, 0.6));
    expect(
      () => GLMapBitmap.decode(Uint8List.fromList([1, 2, 3])),
      throwsInvalid,
    );
    expect(() => GLMapBitmap.fromRgba(Uint8List(8), 2, 2), throwsInvalid);

    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawCircle(const Offset(10, 10), 10, Paint());
    final image = await recorder.endRecording().toImage(20, 20);
    final copied = await GLMapBitmap.fromImage(image);
    image.dispose();
    expect(copied.width, 20);

    final svg = GLMapVectorImageFactory.imageFromSvg(
      'assets/track-arrow.svg',
      scale: 2,
      tint: const Color(0xFF1EB464),
    );
    expect(svg, isNotNull);
    expect(svg!.width, greaterThan(0));
    final plain = GLMapVectorImageFactory.imageFromSvg(
      'assets/track-arrow.svg',
    );
    expect(plain!.width, closeTo(svg.width / 2, 1));
    expect(GLMapVectorImageFactory.imageFromSvg('assets/missing.svg'), isNull);
    for (final native in [bitmap, decoded, copied, svg, plain]) {
      native.dispose();
    }
    expect(bitmap.toPng, throwsDisposed);
  });

  testWidgets('drawables keep their values and leave the map on dispose', (
    tester,
  ) async {
    final map = await pumpMap(tester);
    final bitmap = await square(const Color(0xFF2764E1));
    final image = GLMapImage(3)..setImage(bitmap);
    expect(image.drawOrder, 3);
    map.add(image);
    await frames(tester);
    expect(image.width, closeTo(24, 0.6));
    expect(image.height, closeTo(24, 0.6));
    final position = podgorica.toMapPoint();
    image
      ..position = position
      ..scale = 1.5
      ..angle = 45
      ..offset = const Offset(12, 12)
      ..rotatesWithMap = true
      ..transformMode = GLMapTransformMode.custom
      ..tint = const Color(0xFFFF0000);
    expect(image.position, position);
    expect(image.scale, closeTo(1.5, 1e-9));
    expect(image.angle, closeTo(45, 1e-4));
    expect(image.offset.dx, closeTo(12, 0.5));
    expect(image.offset.dy, closeTo(12, 0.5));
    expect(image.rotatesWithMap, isTrue);
    expect(image.transformMode, GLMapTransformMode.custom);
    expect(image.tint, const Color(0xFFFF0000));
    expect(image.hidden, isFalse);
    image.hidden = true;
    expect(image.hidden, isTrue);
    image
      ..hidden = false
      ..transformMode = GLMapTransformMode.off;

    final text = GLMapVectorStyle.createStyle(
      '{text-color:#172B4D;font-size:15;font-stroke-width:1pt;font-stroke-color:white;}',
    );
    final label = GLMapLabel(4)
      ..setText('Podgorica', text)
      ..position = position;
    final background = await square(const Color(0xFFFFFFFF), pixels: 60);
    final balloon = GLMapBalloon(8)
      ..setBackgroundImage(background, const EdgeInsets.all(8))
      ..setText('Balloon', text, const EdgeInsets.all(6))
      ..referenceAngle = 90
      ..placeToCenter = false
      ..position = position;
    final lineStyle = GLMapVectorStyle.createStyle(
      '{width:6pt;color:#1EB464;}',
    );
    final line = GLMapVectorObject.createGeoLine(const [
      GLMapGeoPoint(42.43, 19.25),
      GLMapGeoPoint(42.435, 19.26),
      GLMapGeoPoint(42.44, 19.27),
    ]);
    final arrow = GLMapLineArrow(5)
      ..setLineStyle(lineStyle, bitmap)
      ..setLine(line, 1);
    final ruler = GLMapScaleRuler(9)
      ..setPlacement(GLMapPlacement.bottomCenter, const Offset(10, 10), 200)
      ..setBottomTextStyle(text)
      ..setBottomText('scale');
    map
      ..add(label)
      ..add(balloon)
      ..add(arrow)
      ..add(ruler)
      // Adding twice changes nothing.
      ..add(ruler);
    for (var n = 0; n < 40 && label.width == 0; n++) {
      await frames(tester, 250);
    }
    expect(label.width, greaterThan(20));
    expect(label.height, greaterThan(8));
    expect(balloon.width, greaterThan(20));
    expect(ruler.drawOrder, 9);

    // The balloon moves to the first possible position that fits the view.
    final east = (position.x / 1024).roundToDouble() * 1024;
    final north = (position.y / 1024).roundToDouble() * 1024;
    final route = GLMapTrackData.fromPoints(
      Float64List.fromList([east, north, east + 122880, north]),
    );
    final places = route.sample(Float64List.fromList([40960]));
    expect(places, [east + 40960, north, 1, 0]);
    balloon.setPossiblePositions(places);
    for (var n = 0; n < 40 && balloon.position == position; n++) {
      await frames(tester, 100);
    }
    expect(balloon.position, GLMapPoint(east + 40960, north));
    expect(() => balloon.setPossiblePositions(Float64List(6)), throwsInvalid);
    balloon.setPossiblePositions(Float64List(0));
    route.dispose();
    ruler.setBottomText(null);

    map.remove(label);
    map.remove(label);
    label.position = position;
    map.add(label);
    map.removeAllObjects();
    await frames(tester, 100);
    map
      ..add(image)
      ..add(label);
    // Disposing a drawn object removes it from its map.
    label.dispose();
    label.dispose();
    expect(label.isDisposed, isTrue);
    expect(() => label.position, throwsDisposed);
    expect(() => map.add(label), throwsDisposed);
    await frames(tester, 200);
    for (final native in [
      image,
      balloon,
      arrow,
      ruler,
      line,
      lineStyle,
      text,
      background,
      bitmap,
    ]) {
      native.dispose();
    }
    await frames(tester, 200);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vector layer updates report ready, superseded or cancelled', (
    tester,
  ) async {
    final map = await pumpMap(tester);
    final green = GLMapVectorCascadeStyle.createStyle(
      'line{width:4pt;color:#00AA44;} area{fill-color:#00AA4440;}',
    );
    final blue = GLMapVectorCascadeStyle.createStyle(
      'line{width:7pt;color:#2650D6;}',
    );
    final objects = GLMapVectorObjectList()
      ..add(GLMapVectorObject.createGeoLine(points));
    final layer = GLMapVectorLayer(2);
    expect(layer.simplification, 1.5);
    layer.simplification = 0;
    expect(layer.simplification, 0);
    map.add(layer);
    expect(
      await layer.setVectorObjects(objects, green),
      GLMapDrawObjectUpdateResult.ready,
    );
    final results = await Future.wait([
      layer.setVectorObjects(objects, blue),
      layer.setVectorObjects(objects, green),
      layer.setVectorObjects(objects, blue),
    ]);
    debugPrint('overlapping updates: ${results.map((r) => r.name).toList()}');
    expect(results.last, GLMapDrawObjectUpdateResult.ready);
    expect(
      results.take(2),
      everyElement(
        isIn([
          GLMapDrawObjectUpdateResult.ready,
          GLMapDrawObjectUpdateResult.superseded,
        ]),
      ),
    );
    final single = GLMapVectorObject.createGeoLine(points.sublist(0, 2));
    expect(
      await layer.setVectorObject(single, green),
      GLMapDrawObjectUpdateResult.ready,
    );

    final state = map.state!;
    final near = state.findNearestPointNearObject(
      points[0].toMapPoint(),
      single,
      20,
    );
    expect(near, isNotNull);
    expect(near!.toGeoPoint().lat, closeTo(points[0].lat, 1e-3));
    expect(
      state.findNearestPointNearObject(
        const GLMapGeoPoint(42.6, 19.6).toMapPoint(),
        single,
        20,
      ),
      isNull,
    );
    state.dispose();

    final big = GLMapVectorObjectList();
    for (var n = 0; n < 2000; n++) {
      big.addPoint(GLMapGeoPoint(42.3 + n * 0.0001, 19.1 + (n % 50) * 0.002));
    }
    final dots = GLMapVectorCascadeStyle.createStyle(
      'node{icon-image:"circle.svg";icon-scale:0.3;}',
    );
    final pending = layer.setVectorObjects(big, dots);
    layer.dispose();
    final last = await pending.timeout(const Duration(seconds: 10));
    debugPrint('update of a disposed layer: ${last.name}');
    expect(
      last,
      isIn([
        GLMapDrawObjectUpdateResult.cancelled,
        GLMapDrawObjectUpdateResult.ready,
      ]),
    );
    expect(() => layer.setVectorObjects(objects, green), throwsDisposed);
    for (final native in [objects, big, single, green, blue, dots]) {
      native.dispose();
    }
  });

  testWidgets('tracks and marker layers draw data objects', (tester) async {
    final map = await pumpMap(tester, zoom: 13);
    final data = GLMapTrackData.fromGeoPoints(
      Float64List.fromList([
        for (final point in points) ...[point.lat, point.lon],
      ]),
      color: const Color(0xFF2764E1),
    );
    final wide = GLMapVectorStyle.createStyle('{width:7pt;}');
    final track = GLMapTrack(4)..setData(data, wide);
    // Both ends of the progress part are unset until they are given.
    expect(track.progressIndex, isNaN);
    expect(track.progressEndIndex, isNaN);
    track
      ..progressColor = const Color(0xFF808080)
      ..progressIndex = 1.5
      ..progressEndIndex = 1.75;
    expect(track.progressIndex, 1.5);
    expect(track.progressEndIndex, 1.75);
    expect(track.progressColor, const Color(0xFF808080));
    map.add(track);
    await frames(tester);
    final thin = GLMapVectorStyle.createStyle('{width:3pt;}');
    track.style = thin;
    final state = map.state!;
    final onTrack = state.findNearestPointNearTrack(
      points[1].toMapPoint(),
      data,
      20,
    );
    expect(onTrack, isNotNull);
    expect(onTrack!.toGeoPoint().lon, closeTo(points[1].lon, 1e-3));
    state.dispose();
    track.setData(null, thin);

    final pin = await square(const Color(0xFFE34B52), pixels: 40);
    final styles = GLMapMarkerStyleCollection();
    expect(styles.addStyle('pin', pin), 0);
    expect(styles.addStyle('other', pin), 1);
    final cascade = GLMapVectorCascadeStyle.createStyle(
      'node{icon-image:"pin";}'
      'node[count]{icon-image:"other";text:eval(tag("count"));text-color:black;font-size:13;}',
    );
    final objects = GLMapVectorObject.createFromGeoJSON(features(points));
    final layer = GLMapMarkerLayer(objects, cascade, styles, drawOrder: 5);
    map.add(layer);
    await frames(tester, 800);
    final first = objects[0];
    final found = layer.objectsNearPoint(map, points[0].toMapPoint(), 15);
    expect(found, hasLength(1));
    expect(found.single, first);
    expect(found.single.valueForKey('name')!.asString(), 'Place 1');
    expect(
      layer.objectsNearPoint(
        map,
        const GLMapGeoPoint(42.5, 19.4).toMapPoint(),
        15,
      ),
      isEmpty,
    );
    expect(layer.markerIsGrouped(first), isFalse);

    const moved = [GLMapGeoPoint(42.4391, 19.265)];
    final next = GLMapVectorObject.createFromGeoJSON(features(moved));
    layer.replace(next);
    await frames(tester, 800);
    expect(layer.objectsNearPoint(map, points[0].toMapPoint(), 15), isEmpty);
    final replaced = layer.objectsNearPoint(map, moved[0].toMapPoint(), 15);
    expect(replaced.single, next[0]);
    final other = GLMapMarkerStyleCollection()..addStyle('pin', pin);
    layer.changeStyle(other);
    await frames(tester, 300);

    // A radius wider than the view puts every marker into one cluster.
    final clustered = GLMapMarkerLayer(
      objects,
      cascade,
      styles,
      clusteringRadius: 2000,
      drawOrder: 6,
    );
    map.add(clustered);
    await frames(tester, 1000);
    expect(clustered.markerIsGrouped(first), isTrue);

    for (final native in [
      clustered,
      layer,
      track,
      objects,
      next,
      styles,
      other,
      cascade,
      data,
      wide,
      thin,
      pin,
    ]) {
      native.dispose();
    }
    expect(() => styles.addStyle('late', pin), throwsDisposed);
    await frames(tester, 200);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
