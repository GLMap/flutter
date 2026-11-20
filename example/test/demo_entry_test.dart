import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap_example/main.dart' as app;
import 'package:glroute/glroute.dart';
import 'package:glsearch/glsearch.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'default entry opens the SDK catalog and reports initialization',
    (tester) async {
      await app.main();
      await tester.pumpAndSettle();
      expect(find.byType(app.DemoCatalog), findsOneWidget);
      expect(find.text('GLMap · Flutter'), findsOneWidget);
      expect(find.byKey(const Key('open-lifecycle')), findsOneWidget);
      expect(app.demos, hasLength(20));
      // The host process has no native SDK, so the catalog shows why it cannot start.
      expect(find.textContaining('Initialization failed'), findsOneWidget);
    },
  );

  test('data sets and states keep the native numbering', () {
    expect(GLMapInfoDataSet.all, GLMapInfoDataSet.values.toSet());
    expect(GLMapInfoDataSet.values, [
      GLMapInfoDataSet.map,
      GLMapInfoDataSet.navigation,
      GLMapInfoDataSet.elevation,
    ]);
    expect(GLMapInfoState.downloaded.index, 2);
    expect(GLMapInfoState.inProgress.index, 5);
  });

  test('search values keep the native numbering; a request is plain data', () {
    expect(GLSearchRequestType.values, [
      GLSearchRequestType.search,
      GLSearchRequestType.autocomplete,
    ]);
    expect(GLSearchMatchType.values, [
      GLSearchMatchType.wordStart,
      GLSearchMatchType.word,
      GLSearchMatchType.exact,
    ]);
    expect(GLSearchAddressStyle.all.index, 3);
    expect(GLSearchTagSet.region.index, 3);
    expect(GLSearchGeometryKind.relation.index, 3);
    final request = GLSearchRequest(GLSearchRequestType.autocomplete, 'pod');
    expect(request.limit, 0);
    expect(request.center, isNull);
    expect(request.categories, isNull);
    request
      ..text = 'podgorica'
      ..limit = 5;
    // Nothing runs, so there is nothing to cancel.
    request.cancel();
    expect(request.text, 'podgorica');
  });

  test(
    'route values keep the native numbering; options start at the defaults',
    () {
      expect(GLRouteMode.values, hasLength(10));
      expect(GLRouteMode.straight.index, 3);
      expect(GLRouteMode.motorcycle.index, 9);
      expect(GLRoutePointType.values, [
        GLRoutePointType.breakPoint,
        GLRoutePointType.through,
        GLRoutePointType.via,
        GLRoutePointType.breakThrough,
      ]);
      expect(GLManeuverType.values, hasLength(46));
      expect(GLManeuverType.continueManeuver.index, 8);
      expect(GLManeuverType.left.index, 15);
      expect(GLManeuverType.roundaboutEnter.index, 26);
      expect(GLManeuverType.parkVehicle.index, 45);
      expect(GLRouteTurnLane.mergeToRight.index, 10);
      expect(GLRouteBikeType.mountain.index, 3);
      expect(GLRoutePedestrianType.hiking.index, 4);
      final options = CostingOptionsTruck();
      expect(options.road.penalties.maneuverPenalty.isNaN, isTrue);
      expect(options.vehicle.height.isNaN, isTrue);
      expect(options.hazmat, isFalse);
      expect(CostingOptionsBicycle().bicycleType, GLRouteBikeType.hybrid);
      expect(
        CostingOptionsPedestrian().type,
        GLRoutePedestrianType.defaultType,
      );
      const point = GLRoutePoint(GLMapGeoPoint(42.43, 19.26), heading: 90);
      expect(point.type, GLRoutePointType.breakPoint);
      expect(
        point,
        const GLRoutePoint(GLMapGeoPoint(42.43, 19.26), heading: 90),
      );
    },
  );
}
