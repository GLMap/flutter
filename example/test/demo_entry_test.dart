import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap_example/main.dart' as app;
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
}
