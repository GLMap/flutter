import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glmap/glmap.dart';
import 'package:glsearch/glsearch.dart';
import 'package:integration_test/integration_test.dart';

import 'support.dart';

const _wait = Duration(seconds: 30);
const _kotor = GLMapGeoPoint(42.4247, 18.7712);

/// Reads every object of [objects] and releases the list and its wrappers.
List<T> _read<T>(
  GLMapVectorObjectList objects,
  T Function(GLMapVectorObject) read,
) {
  final result = <T>[];
  for (var n = 0; n < objects.length; n++) {
    final object = objects[n];
    result.add(read(object));
    object.dispose();
  }
  objects.dispose();
  return result;
}

GLMapBBox _box(GLMapGeoPoint southWest, GLMapGeoPoint northEast) =>
    GLMapBBox.fromPoints([
      GLMapPoint.fromGeoPoint(southWest),
      GLMapPoint.fromGeoPoint(northEast),
    ]);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Android converts points in the native library, which the first test loads.
  late final center = GLMapPoint.fromGeoPoint(podgorica);
  late final kotorArea = _box(
    const GLMapGeoPoint(42.40, 18.74),
    const GLMapGeoPoint(42.45, 18.80),
  );
  late GLMapLocaleSettings english, russian;
  late GLSearchCategory restaurant;

  GLSearchRequest request(
    String text, {
    GLSearchRequestType type = GLSearchRequestType.search,
    int limit = 0,
    List<String>? categories,
    GLMapLocaleSettings? locale,
  }) => GLSearchRequest(
    type,
    text,
    center: podgorica,
    limit: limit,
    locales: (locale ?? english).localesOrder,
    categories: categories,
  );

  String name(GLMapVectorObject object) =>
      object.localizedName(english)?.asString() ?? '';

  /// Runs a search with [setup] and reads its results.
  Future<List<T>> run<T>(
    void Function(GLSearch) setup,
    T Function(GLMapVectorObject) read,
  ) async {
    final search = GLSearch()..setLocaleSettings(english);
    setup(search);
    final found = await search.searchAsync().timeout(_wait);
    search.dispose();
    return _read(found, read);
  }

  testWidgets('the package needs GLMapManager.initialize', (tester) async {
    try {
      GLSearchCategories.shared;
      // A suite started again in the same process finds the SDK initialized.
      debugPrint('SEARCH_INIT already initialized');
    } on GLMapException catch (error) {
      expect(error.kind, GLMapErrorKind.notInitialized);
      final notInitialized = throwsGLMap(GLMapErrorKind.notInitialized);
      expect(GLSearch.new, notInitialized);
      expect(() => GLSearchFilter('a'), notInitialized);
      expect(() => GLSearch.splitByWords('a b'), notInitialized);
      expect(() => GLSearch.nearest(podgorica, 10), notInitialized);
      expect(
        () => GLSearchRequest(GLSearchRequestType.search, 'a').startOffline(),
        notInitialized,
      );
      debugPrint('SEARCH_INIT fresh process');
    }
    await initializeSdk();
    english = GLMapLocaleSettings(['en', 'native']);
    russian = GLMapLocaleSettings(['ru', 'native']);
    restaurant = GLSearchCategories.shared.findByIdentifier('restaurant')!;
  });

  testWidgets('a request finds places with display data and localized names', (
    tester,
  ) async {
    final found = await request('Podgorica').startOffline().timeout(_wait);
    expect(found.length, greaterThan(3));
    final city = found[0];
    expect(name(city), 'Podgorica');
    expect(city.type, GLMapVectorObjectType.point);
    expect(GLSearch.geometryKind(city), GLSearchGeometryKind.point);
    expect(city.point.toGeoPoint().distance(podgorica), lessThan(5000));
    // The tags of the map stay on a result; its name is the one the request chose.
    expect(city.valueForKey('place')?.asString(), 'city');
    expect(city.localizedName(russian)?.asString(), 'Podgorica');
    expect(city.valueForKey('no-such-tag'), isNull);
    final info = GLSearch.displayInfo(city, english);
    expect(info.title?.asString(), 'Podgorica');
    expect(info.secondaryText?.asString(), 'Montenegro');
    expect(info.types, contains('city'));
    expect(info.category?.identifier, 'city');
    expect(info.category?.iconName, isNotEmpty);
    expect(info.category, GLSearch.searchCategory(city));
    expect(GLSearch.matchedCategoryTags(city).values, isNotEmpty);
    expect(
      GLSearch.localizedAddressNames(
        city,
        english,
      ).map((value) => value.asString()),
      contains('Montenegro'),
    );
    for (final style in GLSearchAddressStyle.values) {
      final address = GLSearch.address(city, style, english);
      expect(
        address?.asString(),
        anyOf(isNull, isNotEmpty),
        reason: style.name,
      );
    }
    expect(
      GLSearch.address(city, GLSearchAddressStyle.all, english)?.asString(),
      contains('Montenegro'),
    );
    info.category?.dispose();
    city.dispose();
    final kinds = _read(found, GLSearch.geometryKind).toSet();
    expect(kinds, contains(GLSearchGeometryKind.line));

    final limited = await request(
      'Podgorica',
      limit: 2,
    ).startOffline().timeout(_wait);
    expect(limited.length, 2);
    limited.dispose();

    // Names and display data follow the languages of the request.
    final local = await request(
      'Подгорица',
      limit: 3,
      locale: russian,
    ).startOffline().timeout(_wait);
    final first = local[0];
    expect(first.localizedName(russian)?.asString(), 'Подгорица');
    expect(
      GLSearch.displayInfo(first, russian).secondaryText?.asString(),
      'Черногория',
    );
    first.dispose();
    local.dispose();

    // A request can be started more than once and with a view hint.
    final again = request('Podgorica', limit: 5)
      ..visibleArea = _box(
        const GLMapGeoPoint(42.38, 19.18),
        const GLMapGeoPoint(42.48, 19.34),
      );
    final results = await Future.wait([
      again.startOffline(),
      again.startOffline(),
    ]).timeout(_wait);
    expect(results.map((list) => list.length), [5, 5]);
    for (final list in results) {
      list.dispose();
    }
    debugPrint('SEARCH_REQUEST kinds=$kinds');
  });

  testWidgets('a request filters by category and may have nothing to search', (
    tester,
  ) async {
    final places = await request(
      '',
      categories: ['restaurant'],
      limit: 8,
    ).startOffline().timeout(_wait);
    expect(places.length, 8);
    final found = _read(places, (object) {
      final category = GLSearch.searchCategory(object);
      final result = (
        category?.identifier,
        object.valueForKey('amenity')?.asString(),
        object.point.toGeoPoint().distance(podgorica),
      );
      category?.dispose();
      return result;
    });
    for (final (category, amenity, distance) in found) {
      expect(category, 'restaurant');
      expect(amenity, 'restaurant');
      expect(distance, lessThan(20000));
    }

    // A text narrows a category and its sub categories.
    final pizza = await request(
      'pizza',
      categories: ['food'],
      limit: 5,
    ).startOffline().timeout(_wait);
    final parents = _read(pizza, (object) {
      final category = GLSearch.searchCategory(object);
      return category?.identifier == 'food'
          ? 'food'
          : category?.parent?.identifier;
    });
    expect(parents, isNotEmpty);
    expect(parents.toSet(), {'food'});

    await expectLater(
      request('', categories: ['no-such-category']).startOffline(),
      throwsGLMap(GLMapErrorKind.system),
    );

    // Nothing to search for is an empty result, not an error.
    for (final nothing in [
      request(''),
      request('', categories: []),
      request('p', type: GLSearchRequestType.autocomplete),
    ]) {
      final empty = await nothing.startOffline().timeout(_wait);
      expect(empty.length, 0);
      empty.dispose();
      nothing.cancel();
    }
    final suggestions = await request(
      'pod',
      type: GLSearchRequestType.autocomplete,
      limit: 4,
    ).startOffline().timeout(_wait);
    final names = _read(suggestions, name);
    expect(names, hasLength(4));
    expect(names.every((name) => name.toLowerCase().contains('pod')), isTrue);
  });

  testWidgets('a request can be cancelled and started again', (tester) async {
    final search = request('restoran');
    // Without a running search there is nothing to cancel.
    search.cancel();
    var cancelled = 0;
    for (var round = 0; round < 4; round++) {
      final outcomes = [
        for (var n = 0; n < 2; n++)
          search.startOffline().then<Object>(
            (value) => value,
            onError: (Object error) => error,
          ),
      ];
      search
        ..cancel()
        ..cancel();
      // Cancellation may race completion, but every search has to settle.
      for (final outcome in await Future.wait(outcomes).timeout(_wait)) {
        if (outcome is GLMapVectorObjectList) {
          outcome.dispose();
        } else {
          expect(
            outcome,
            isA<GLMapException>().having(
              (e) => e.isCancelled,
              'cancelled',
              true,
            ),
          );
          cancelled++;
        }
      }
    }
    expect(cancelled, greaterThan(0));
    final found = await search.startOffline().timeout(_wait);
    expect(found.length, greaterThan(0));
    found.dispose();
    debugPrint('SEARCH_CANCEL cancelled=$cancelled of 8');
  });

  testWidgets('the engine applies limits, center, area, tiles and object types', (
    tester,
  ) async {
    // A new search ranks with the languages of the system.
    final search = GLSearch()..addFilter(GLSearchFilter('Podgorica'));
    expect(search.limit, 100);
    expect(search.center, GLMapPoint.zero);
    expect(search.bbox.isEmpty, isTrue);
    expect(search.needEnclosingAreas, isFalse);
    expect(search.objectTypes, {
      GLMapVectorObjectType.point,
      GLMapVectorObjectType.line,
      GLMapVectorObjectType.polygon,
      GLMapVectorObjectType.relation,
    });
    search.center = center;
    // The engine keeps whole internal map units.
    expect(search.center.x, closeTo(center.x, 1));
    expect(search.center.y, closeTo(center.y, 1));
    // JSON keeps the settings and the filters.
    search
      ..needEnclosingAreas = true
      ..limit = 7;
    final copy = GLSearch.fromJSON(search.toJSON())!;
    expect(copy.limit, 7);
    expect(copy.center.x, closeTo(center.x, 1));
    expect(copy.center.y, closeTo(center.y, 1));
    expect(copy.needEnclosingAreas, isTrue);
    expect(_read(copy.search(), name), _read(search.search(), name));
    copy.dispose();
    expect(GLSearch.fromJSON('not json'), isNull);
    search
      ..needEnclosingAreas = false
      ..limit = 100;
    final all = await search.searchAsync().timeout(_wait);
    expect(all.length, inInclusiveRange(50, 100));
    // The blocking search finds the same.
    final same = search.search();
    expect(_read(same, name), _read(all, name));

    search.limit = 3;
    expect(search.limit, 3);
    final few = _read(search.search(), name);
    expect(few, hasLength(3));
    expect(few.first, 'Podgorica');

    search
      ..limit = 100
      ..objectTypes = {GLMapVectorObjectType.line};
    expect(search.objectTypes, {GLMapVectorObjectType.line});
    final lines = _read(search.search(), (object) => object.type);
    expect(lines, isNotEmpty);
    expect(lines.toSet(), {GLMapVectorObjectType.line});
    search.objectTypes = {GLMapVectorObjectType.point};
    final points = _read(search.search(), (object) => object.type);
    expect(points.toSet(), {GLMapVectorObjectType.point});
    expect(points.length, greaterThan(lines.length));
    search.dispose();

    // Results near the center come first.
    Future<List<GLMapGeoPoint>> restaurants(void Function(GLSearch) setup) =>
        run((search) {
          search
            ..addFilter(GLSearchFilter.withCategory(restaurant))
            ..limit = 10;
          setup(search);
        }, (object) => object.point.toGeoPoint());
    final here = await restaurants((search) => search.center = center);
    final there = await restaurants(
      (search) => search.center = GLMapPoint.fromGeoPoint(_kotor),
    );
    expect(here, hasLength(10));
    expect(there, hasLength(10));
    expect(here.every((point) => point.distance(podgorica) < 3000), isTrue);
    expect(there.every((point) => point.distance(_kotor) < 3000), isTrue);

    // An area and a set of tiles limit the search, whatever the center.
    final inArea = await restaurants((search) {
      search
        ..center = center
        ..bbox = kotorArea;
      final box = search.bbox;
      expect(box.origin.x, closeTo(kotorArea.origin.x, 1));
      expect(box.origin.y, closeTo(kotorArea.origin.y, 1));
      expect(box.size.x, closeTo(kotorArea.size.x, 1));
      expect(box.size.y, closeTo(kotorArea.size.y, 1));
    });
    expect(inArea, hasLength(10));
    expect(
      inArea.every((point) => kotorArea.contains(point.toMapPoint())),
      isTrue,
    );
    final tiles = GLMapManager.vectorTilesAtBBox(kotorArea);
    final inTiles = await restaurants((search) {
      search
        ..center = center
        ..setTiles(tiles);
    });
    expect(inTiles, hasLength(10));
    expect(inTiles.every((point) => point.distance(_kotor) < 30000), isTrue);
    expect(inTiles.every((point) => point.distance(podgorica) > 20000), isTrue);

    // A search without filters finds nothing.
    expect(await run((search) => search.center = center, name), isEmpty);
    debugPrint(
      'SEARCH_ENGINE lines=${lines.length} points=${points.length} tiles=${tiles.length}',
    );
  });

  testWidgets('filters match by tag set, tag, category and match type', (
    tester,
  ) async {
    Future<List<String>> names(GLSearchFilter filter, {int limit = 100}) {
      final result = run((search) {
        search
          ..addFilter(filter)
          ..center = center
          ..limit = limit;
      }, name);
      // The search has its own copy of the filter.
      filter.dispose();
      return result;
    }

    final text = GLSearchFilter('Podgor');
    expect(text.matchType, GLSearchMatchType.wordStart);
    final starts = await names(text);
    expect(starts.length, greaterThan(10));
    expect(starts, contains('Podgorica'));
    for (final type in [GLSearchMatchType.word, GLSearchMatchType.exact]) {
      final filter = GLSearchFilter('Podgor')..matchType = type;
      expect(filter.matchType, type);
      final whole = await names(filter);
      expect(whole, isNotEmpty, reason: type.name);
      expect(whole.toSet(), {'Podgor'}, reason: type.name);
    }

    final inNames = await names(
      GLSearchFilter('Podgorica', tagSets: {GLSearchTagSet.name}),
    );
    final inAddresses = await names(
      GLSearchFilter('Podgorica', tagSets: {GLSearchTagSet.address}),
    );
    expect(inNames, contains('Podgorica'));
    expect(inAddresses, isNotEmpty);
    expect(inNames.length, greaterThan(inAddresses.length));
    final inBoth = await names(
      GLSearchFilter(
        'Podgorica',
        tagSets: {
          GLSearchTagSet.name,
          GLSearchTagSet.altName,
          GLSearchTagSet.address,
          GLSearchTagSet.region,
          GLSearchTagSet.container,
        },
      ),
    );
    expect(inBoth.length, greaterThanOrEqualTo(inNames.length));
    expect(await names(GLSearchFilter('Podgorica', tagSets: {})), isEmpty);
    // A text filter looks into the tags added to it.
    final byTags = await names(
      GLSearchFilter('Podgorica', tagSets: {})..addTags(['name', 'name:en']),
    );
    expect(byTags, contains('Podgorica'));

    final byCategory = GLSearchFilter.withCategory(restaurant);
    final byTag = GLSearchFilter.withTag('restaurant', 'amenity');
    expect(byCategory.matchType, GLSearchMatchType.exact);
    expect(byTag.matchType, GLSearchMatchType.exact);
    final first = await names(byCategory, limit: 10);
    expect(first, hasLength(10));
    expect(await names(byTag, limit: 10), first);
    // The value of a tag has to match as a whole, unless asked otherwise.
    expect(await names(GLSearchFilter.withTag('restau', 'amenity')), isEmpty);
    final byStart = await names(
      GLSearchFilter.withTag('restau', 'amenity')
        ..matchType = GLSearchMatchType.wordStart,
      limit: 10,
    );
    expect(byStart.toSet(), first.toSet());

    // Every filter of a search has to pass.
    final both = await run((search) {
      search
        ..addFilter(GLSearchFilter.withCategory(restaurant))
        ..addFilter(GLSearchFilter('pod', tagSets: {GLSearchTagSet.name}))
        ..center = center;
    }, name);
    expect(both, isNotEmpty);
    expect(both.every((name) => name.toLowerCase().contains('pod')), isTrue);
    expect(both.length, lessThan(100));
    debugPrint(
      'SEARCH_FILTERS starts=${starts.length} names=${inNames.length} addresses=${inAddresses.length} tags=${byTags.length} both=$both',
    );
  });

  testWidgets('categories form a tree and classify objects', (tester) async {
    final categories = GLSearchCategories.shared;
    expect(identical(categories, GLSearchCategories.shared), isTrue);
    final top = categories.top;
    expect(top.length, greaterThan(5));
    for (final category in top) {
      expect(category.identifier, isNotEmpty);
      expect(category.iconName, isNotEmpty);
      expect(category.localizedName(english)?.asString(), isNotEmpty);
      expect(category.parent, isNull);
    }
    final food = top.firstWhere((category) => category.identifier == 'food');
    final children = food.children;
    expect(children, contains(restaurant));
    expect(children.first.parent, food);
    expect(restaurant.parent, food);
    expect(restaurant.parent.hashCode, food.hashCode);
    expect(restaurant, isNot(food));
    expect(restaurant.localizedName(english)?.asString(), 'restaurant');
    final translated = restaurant.localizedName(russian)?.asString();
    expect(translated, isNotEmpty);

    expect(categories.findByIdentifier('restaurant'), restaurant);
    expect(categories.findByIdentifier('no-such-category'), isNull);
    expect(categories.findByName('restaurant'), restaurant);
    expect(categories.findByName('no such category'), isNull);
    expect(
      categories.findByIconName(restaurant.iconName!)?.iconName,
      restaurant.iconName,
    );
    expect(categories.findByIconName('no-such-icon'), isNull);
    final started = categories.startedWith(['rest'], english);
    expect(started, contains(restaurant));
    expect(
      started.every(
        (category) =>
            category.localizedName(english)!.asString()!.contains('rest'),
      ),
      isTrue,
    );
    expect(categories.startedWith(['zzzz'], english), isEmpty);

    // The reference object has the tags that define the category.
    final reference = restaurant.refObject;
    expect(reference.valueForKey('amenity')?.asString(), 'restaurant');
    expect(GLSearch.searchCategory(reference), isNull);
    restaurant.fillObjectCategory(reference);
    expect(GLSearch.searchCategory(reference), restaurant);
    final matched = GLSearch.matchedCategoryTags(reference);
    expect(matched.values.map((value) => value.asString()), ['restaurant']);
    // A tag hash of an object selects the tag of a filter.
    final byHash = GLSearchFilter('restaurant', tagSets: {})
      ..addTagHash(matched.keys.single)
      ..matchType = GLSearchMatchType.exact;
    final found = await run((search) {
      search
        ..addFilter(byHash)
        ..center = center
        ..limit = 5;
    }, (object) => object.valueForKey('amenity')?.asString());
    expect(found, List.filled(5, 'restaurant'));
    byHash.dispose();

    // Categories are found from the tags of any object.
    final objects = GLMapVectorObject.createFromGeoJSON(
      '{"type":"FeatureCollection","features":['
      '{"type":"Feature","properties":{"amenity":"restaurant"},"geometry":{"type":"Point","coordinates":[19.26,42.43]}},'
      '{"type":"Feature","properties":{"note":"nothing"},"geometry":{"type":"Point","coordinates":[19.27,42.43]}}]}',
    );
    final known = objects[0], unknown = objects[1];
    expect(GLSearch.searchCategory(known), isNull);
    expect(GLSearch.matchedCategoryTags(known), isEmpty);
    GLSearch.fillSearchCategory(objects);
    expect(GLSearch.searchCategory(known), restaurant);
    expect(GLSearch.searchCategory(unknown), isNull);
    food.fillObjectCategory(unknown);
    expect(GLSearch.searchCategory(unknown), isNull);
    final info = GLSearch.displayInfo(known, english);
    expect(info.category, restaurant);
    debugPrint(
      'SEARCH_CATEGORIES top=${top.length} food=${children.length} ru=$translated info=${info.title}/${info.secondaryText}/${info.types}',
    );

    final copy = categories.findByIdentifier('restaurant')!;
    copy.dispose();
    copy.dispose();
    expect(copy.isDisposed, isTrue);
    expect(() => copy.identifier, throwsDisposed);
    expect(() => copy.children, throwsDisposed);
    expect(() => GLSearchFilter.withCategory(copy), throwsDisposed);
    // Another wrapper of the same category keeps working.
    expect(restaurant.identifier, 'restaurant');
    for (final GLNativeObject object in [
      known,
      unknown,
      objects,
      reference,
      ...top,
      ...children,
      ...started,
    ]) {
      object.dispose();
    }
  });

  testWidgets('the nearest object, words and addresses of a place', (
    tester,
  ) async {
    expect(GLSearch.splitByWords('Bulevar Svetog Petra, 5'), [
      'Bulevar',
      'Svetog',
      'Petra',
      '5',
    ]);

    final anything = GLSearch.nearest(podgorica, 300)!;
    expect(anything.point.toGeoPoint().distance(podgorica), lessThan(300));
    anything.dispose();
    expect(GLSearch.nearest(podgorica, 300, filters: []), isNotNull);
    // The middle of the South Pacific.
    expect(
      GLSearch.nearest(const GLMapGeoPoint(-48.87, -123.39), 1000),
      isNull,
    );
    final filter = GLSearchFilter.withCategory(restaurant);
    final place = GLSearch.nearest(podgorica, 2000, filters: [filter])!;
    expect(GLSearch.searchCategory(place), restaurant);
    expect(place.valueForKey('amenity')?.asString(), 'restaurant');
    expect(name(place), isNotEmpty);
    expect(
      GLSearch.nearest(_kotor, 2000, filters: [filter])!.point,
      isNot(place.point),
    );
    expect(GLSearch.nearest(podgorica, 1, filters: [filter]), isNull);
    filter.dispose();
    expect(
      () => GLSearch.nearest(podgorica, 2000, filters: [filter]),
      throwsDisposed,
    );

    final region = GLSearch.address(
      place,
      GLSearchAddressStyle.region,
      english,
    );
    final all = GLSearch.address(place, GLSearchAddressStyle.all, english);
    expect(region?.asString(), contains('Montenegro'));
    expect(all?.asString(), contains('Montenegro'));
    expect(
      all!.asString()!.length,
      greaterThanOrEqualTo(region!.asString()!.length),
    );
    expect(
      GLSearch.address(place, GLSearchAddressStyle.region, russian)?.asString(),
      contains('Черногория'),
    );
    final names = GLSearch.localizedAddressNames(place, english);
    expect(names.map((value) => value.asString()), contains('Montenegro'));
    // A search can load the enclosing areas for the addresses of its results.
    final addresses = await run((search) {
      search
        ..addFilter(GLSearchFilter.withCategory(restaurant))
        ..center = center
        ..limit = 5
        ..needEnclosingAreas = true;
      expect(search.needEnclosingAreas, isTrue);
    }, (object) => GLSearch.address(object, GLSearchAddressStyle.all, english));
    expect(addresses, hasLength(5));
    expect(
      addresses.every((address) => address!.asString()!.contains('Montenegro')),
      isTrue,
    );
    debugPrint('SEARCH_PLACE ${name(place)}: $region | $all, names=$names');
    place.dispose();
    expect(() => GLSearch.searchCategory(place), throwsDisposed);
    expect(
      () => GLSearch.address(place, GLSearchAddressStyle.all, english),
      throwsDisposed,
    );
  });

  testWidgets(
    'cancel and dispose settle a running search; disposed objects throw',
    (tester) async {
      final search = GLSearch()
        ..setLocaleSettings(english)
        ..addFilter(GLSearchFilter('a'))
        ..center = center;
      // Nothing runs yet.
      search.cancel();
      final outcomes = [
        for (var n = 0; n < 2; n++)
          search.searchAsync().then<Object>(
            (value) => value,
            onError: (Object error) => error,
          ),
      ];
      search
        ..cancel()
        ..cancel();
      for (final outcome in await Future.wait(outcomes).timeout(_wait)) {
        expect(
          outcome,
          isA<GLMapException>().having((e) => e.isCancelled, 'cancelled', true),
        );
      }
      // The search works again after a cancellation.
      final found = await search.searchAsync().timeout(_wait);
      expect(found.length, greaterThan(0));
      found.dispose();

      final pending = search.searchAsync();
      search.dispose();
      search.dispose();
      await expectLater(pending, throwsDisposed);
      expect(search.isDisposed, isTrue);
      expect(search.searchAsync, throwsDisposed);
      expect(search.search, throwsDisposed);
      expect(search.cancel, throwsDisposed);
      expect(() => search.limit, throwsDisposed);
      expect(() => search.limit = 1, throwsDisposed);
      expect(() => search.center, throwsDisposed);
      expect(() => search.bbox = kotorArea, throwsDisposed);
      expect(() => search.objectTypes, throwsDisposed);
      expect(() => search.setLocaleSettings(english), throwsDisposed);
      expect(() => search.setTiles([1]), throwsDisposed);
      // Late answers of the cancelled searches are dropped.
      await Future<void>.delayed(const Duration(milliseconds: 500));

      final filter = GLSearchFilter('a');
      filter.dispose();
      filter.dispose();
      expect(filter.isDisposed, isTrue);
      expect(() => filter.addTag('name'), throwsDisposed);
      expect(() => filter.addTagHash(1), throwsDisposed);
      expect(() => filter.matchType, throwsDisposed);
      expect(() => filter.matchType = GLSearchMatchType.word, throwsDisposed);
      final other = GLSearch();
      expect(() => other.addFilter(filter), throwsDisposed);

      final locale = GLMapLocaleSettings(['en'])..dispose();
      expect(() => other.setLocaleSettings(locale), throwsDisposed);
      other.dispose();
      expect(() => restaurant.localizedName(locale), throwsDisposed);
      expect(
        () => GLSearchCategories.shared.startedWith(['a'], locale),
        throwsDisposed,
      );
    },
  );

  testWidgets('hit tests on a rendered map: labels, relations and polygons', (
    tester,
  ) async {
    final map = await pumpMap(tester, zoom: 15);
    await frames(tester, 2000);
    final state = await map.captureState();
    final size = tester.getSize(find.byType(GLMap));

    // The SDK looks up the object of a label in the maps of the map list, which a map added as a file is not in.
    var labels = 0;
    for (var y = 20.0; y < size.height; y += 60) {
      for (var x = 20.0; x < size.width; x += 60) {
        final object = GLSearch.mapObjectNearPoint(state, Offset(x, y), 30);
        if (object == null) continue;
        labels++;
        expect(object.type, isNot(GLMapVectorObjectType.unknown));
        object.dispose();
      }
    }

    var relations = <GLMapVectorObject>[];
    for (var radius = 40.0; relations.isEmpty && radius < 400; radius *= 2) {
      relations = GLSearch.relationsNearPoint(state, center, radius);
    }
    expect(relations, isNotEmpty);
    final names = <String>{};
    for (final relation in relations) {
      expect(relation.type, GLMapVectorObjectType.relation);
      expect(GLSearch.geometryKind(relation), GLSearchGeometryKind.relation);
      expect(relation.valueForKey('type')?.asString(), isNotEmpty);
      names.add(name(relation));
    }
    final buses = GLSearchFilter.withTag('bus', 'route');
    final ferries = GLSearchFilter.withTag('ferry', 'route');
    final byBus = GLSearch.relationsNearPoint(
      state,
      center,
      400,
      filters: [buses],
    );
    expect(byBus, isNotEmpty);
    expect(
      byBus.every(
        (relation) => relation.valueForKey('route')?.asString() == 'bus',
      ),
      isTrue,
    );
    expect(
      GLSearch.relationsNearPoint(state, center, 400, filters: [ferries]),
      isEmpty,
    );
    // A relation has to pass one of the filters.
    expect(
      GLSearch.relationsNearPoint(
        state,
        center,
        400,
        filters: [ferries, buses],
      ),
      hasLength(byBus.length),
    );

    // The members of a relation are loaded from the map.
    final route = byBus.first;
    final forward = GLSearch.loadMergedRelationLines(route, true)!;
    final backward = GLSearch.loadMergedRelationLines(route, false)!;
    expect(forward.type, GLMapVectorObjectType.line);
    expect(forward.lineCount, greaterThan(0));
    expect(forward.pointCount, greaterThan(2));
    expect(backward.pointCount, greaterThan(2));
    final stops = GLSearch.loadRelationStops(route);
    final roles = stops == null
        ? <String?>[]
        : _read(stops, (stop) => stop.valueForKey('role')?.asString());
    expect(roles.toSet().difference({'stop', 'platform'}), isEmpty);

    // The osm_id tag of a relation is its OpenStreetMap id with a minus sign.
    final id = -int.parse(route.valueForKey('osm_id')!.asString()!);
    expect(id, greaterThan(0));
    final start = GLMapPoint(forward.points(0, 1)[0], forward.points(0, 1)[1]);
    final again = GLSearch.findRelationNearPoint(start, id)!;
    expect(again.type, GLMapVectorObjectType.relation);
    expect(name(again), name(route));
    expect(GLSearch.findRelationNearPoint(start, 1), isNull);
    debugPrint(
      'SEARCH_MAP labels=$labels relations=$names route=${name(route)} id=$id lines=${forward.lineCount}/${backward.lineCount} points=${forward.pointCount}/${backward.pointCount} stops=${roles.length}',
    );
    again.dispose();

    // Only a relation has members.
    final place = GLSearch.nearest(podgorica, 2000)!;
    expect(
      () => GLSearch.loadMergedRelationLines(place, true),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    expect(
      () => GLSearch.loadRelationStops(place),
      throwsGLMap(GLMapErrorKind.invalidArgument),
    );
    final fragments = GLSearch.visiblePolygonFragments(state, place);
    expect(fragments, anyOf(isNull, isA<GLMapVectorObjectList>()));
    fragments?.dispose();

    state.dispose();
    expect(
      () => GLSearch.mapObjectNearPoint(state, const Offset(10, 10), 30),
      throwsDisposed,
    );
    expect(
      () => GLSearch.relationsNearPoint(state, center, 40),
      throwsDisposed,
    );
    expect(
      () => GLSearch.visiblePolygonFragments(state, place),
      throwsDisposed,
    );
    for (final GLNativeObject object in [
      ...relations,
      ...byBus,
      forward,
      backward,
      place,
      buses,
      ferries,
    ]) {
      object.dispose();
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
