# glsearch

Text and category search, autocomplete, the offline search engine and map-object
queries for Flutter on Android and iOS. Depends on `glmap_core`, not on the Map or
Route packages. Search runs without a map widget or renderer.

## Installation

Add [glsearch](https://pub.dev/packages/glsearch) to your Flutter app:

```sh
flutter pub add glsearch
```

## Requirements

Flutter 3.47.4+, Dart `^3.13.3`, Android API 24+ and iOS 16.4+.
Android builds also need SDK Platform 35 and NDK 28.2.13676358 for `package:jni`.
The plugin depends on native GLSearch 2.3.1. Follow the
[Android/iOS host setup](../../README.md#2-configure-the-native-host) before
running your app.

## Search

Call `GLMapManager.initialize` first. For offline search, register or download map data
covering the query area; the demo includes a Montenegro dataset.

```dart
import 'package:glsearch/glsearch.dart';

Future<List<String>> searchPodgorica() async {
  final locale = GLMapLocaleSettings(['en', 'native']);
  final request = GLSearchRequest(
    GLSearchRequestType.search,
    'Podgorica',
    center: const GLMapGeoPoint(42.4341, 19.26),
    locales: locale.localesOrder,
  );
  final places = await request.startOffline();
  final names = [
    for (var n = 0; n < places.length; n++)
      places[n].localizedName(locale)?.asString() ?? '',
  ];
  places.dispose();
  locale.dispose();
  return names;
}
```

- `GLSearchRequest` takes a type (`search` or `autocomplete`), a text, a ranking
  `center`, a `limit`, `locales`, category identifiers and a `visibleArea` hint.
  `startOffline()` searches the maps on the device, `startOnline()` asks the
  search service with a valid key and network access. Both return a
  `GLMapVectorObjectList`; dispose it when you are done.
- Keep the request to call `cancel()` when a query is superseded or its screen
  closes: the pending future then fails with a `GLMapException` of kind
  `cancelled`.
- `GLSearch.displayInfo(object, localeSettings)` gives the title, the second line,
  the types and the `GLSearchCategory` of a result; the object itself has the tags
  of the map, its `point` and its `bbox`.

## The offline engine

`GLSearch` searches the maps on the device with your own conditions:

```dart
final restaurant = GLSearchCategories.shared.findByIdentifier('restaurant')!;
final search = GLSearch()
  ..addFilter(GLSearchFilter.withCategory(restaurant))
  ..addFilter(GLSearchFilter('pizza'))
  ..center = GLMapPoint.fromGeoPoint(const GLMapGeoPoint(42.4341, 19.26))
  ..limit = 20;
final found = await search.searchAsync();
```

- A `GLSearchFilter` matches a text in tag sets (`GLSearchTagSet`), a value of one
  tag (`withTag`) or a category (`withCategory`); `matchType`, `addTag` and
  `addTagHash` refine it. A result passes every filter of the search.
- `limit`, `center`, `bbox`, `objectTypes`, `needEnclosingAreas`, `setTiles` and
  `setLocaleSettings` shape the search. `searchAsync()` runs in the background and
  fails with the kind `cancelled` after `cancel()`; `search()` runs on the calling
  thread.
- `GLSearchCategories.shared` has the category tree: `top`, `startedWith`,
  `findByIdentifier`, `findByName`, `findByIconName`. A `GLSearchCategory` has a
  localized name, an icon name, an identifier, a parent and children.
- `GLSearch.address`, `localizedAddressNames`, `searchCategory`, `geometryKind`,
  `matchedCategoryTags`, `nearest`, `findRelationNearPoint`,
  `loadMergedRelationLines`, `loadRelationStops` and `splitByWords` answer
  questions about one object or one place.
- `GLSearch`, `GLSearchFilter` and `GLSearchCategory` own native objects:
  `dispose()` them. Any other call after it throws a `GLMapException` of kind
  `disposed`; calling the package before `GLMapManager.initialize` fails with
  `notInitialized`.

## Query a displayed map

Hit tests take a Core `GLMapViewState`, so the Search package does not depend on
Map. With `glmap`, get the state from `GLMapController.state` or
`captureState()`:

```dart
final state = await controller.captureState();
final object = GLSearch.mapObjectNearPoint(state, tap.point, 24);
state.dispose();
```

`mapObjectNearPoint` returns the object of the offline maps whose label is drawn
near a point of the view; `relationsNearPoint` returns relations such as transit
routes near a map point, and `visiblePolygonFragments` the drawn parts of a
polygon result. Distances are in logical pixels.

See the [search examples](../../example/lib/demo/search_examples.dart) for search,
result markers, list selection and POI taps. Native SDK and map-data license terms
apply in addition to this package's [LICENSE](LICENSE).
