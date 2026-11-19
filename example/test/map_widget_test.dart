import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('value types compare by value and bounding boxes grow', () {
    const point = GLMapPoint(10, 20);
    expect(point, const GLMapPoint(10, 20));
    expect(point.hashCode, const GLMapPoint(10, 20).hashCode);
    expect(const GLMapGeoPoint(1, 2), isNot(const GLMapGeoPoint(2, 1)));
    expect(GLMapBBox.empty.isEmpty, isTrue);
    final box = GLMapBBox.empty
        .addPoint(point)
        .addPoint(const GLMapPoint(30, 5))
        .addPoint(const GLMapPoint(0, 40));
    expect(box.origin, const GLMapPoint(0, 5));
    expect(box.size, const GLMapPoint(30, 35));
    expect(box.center, const GLMapPoint(15, 22.5));
    expect(box.contains(point), isTrue);
    expect(box.contains(const GLMapPoint(31, 20)), isFalse);
    // A box next to the antimeridian also holds the point one world away.
    expect(box.contains(const GLMapPoint(10 + GLMapPoint.max, 20)), isTrue);
    expect(
      box.intersects(const GLMapBBox(GLMapPoint(30, 40), GLMapPoint(5, 5))),
      isTrue,
    );
    expect(
      box.intersects(const GLMapBBox(GLMapPoint(31, 41), GLMapPoint(5, 5))),
      isFalse,
    );
    expect(GLMapBBox.fromPoints(const [point, GLMapPoint(30, 5)]).size.x, 20);
  });

  test('errors carry their kind', () {
    const error = GLMapException(GLMapErrorKind.cancelled, 'stopped', code: 89);
    expect(error.isCancelled, isTrue);
    expect('$error', 'GLMapException(cancelled, 89): stopped');
    expect(
      const GLMapException(GLMapErrorKind.disposed, 'gone').isCancelled,
      isFalse,
    );
  });

  testWidgets('the map is hosted in one platform view with its camera', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final creations = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
        call,
      ) async {
        if (call.method == 'create') {
          creations.add(Map<Object?, Object?>.from(call.arguments as Map));
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          SystemChannels.platform_views,
          null,
        ),
      );
      var created = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GLMap(
            initialCenter: const GLMapGeoPoint(42.4341, 19.26),
            initialZoom: 12,
            onCreated: (_) => created++,
          ),
        ),
      );
      // The host has no native map view, so no controller is handed out.
      expect(tester.takeException(), isNotNull);
      expect(created, 0);
      expect(creations.single['viewType'], 'software.globus.glmap/view');
      final params = const StandardMessageCodec().decodeMessage(
        ByteData.sublistView(creations.single['params'] as Uint8List),
      ) as Map<Object?, Object?>;
      expect(params, {
        'id': 1,
        'center': [42.4341, 19.26],
        'zoom': 12.0,
      });
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
