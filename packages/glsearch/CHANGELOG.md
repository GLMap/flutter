## Unreleased

- Pin the released native GLSearch 2.3.1 artifacts on Android and iOS.
- Replace the `GLSearch.search` and `pickObject` facade with the classes of the
  native SDK: `GLSearchRequest` with `startOnline()`, `startOffline()` and
  `cancel()`, the offline engine `GLSearch` with `GLSearchFilter`,
  `GLSearchCategories` and `GLSearchCategory`, and hit tests that take a
  `GLMapViewState`. Results are `GLMapVectorObject` lists with the tags of the map.
- Call the native SDK directly; Android builds need the NDK of `package:jni`.

## 0.1.0-beta.1

- Pin the released native GLSearch 2.2.0 artifacts on Android and iOS; rebuild
  the native app and initialize Core before using Search.

- Add online/offline text search, category filters and autocomplete.
- Support cancellation and queries of objects on an optional displayed map.
- Depend only on `glmap_core`; text search works without a map renderer.
