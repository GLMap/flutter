import 'dart:async';

import 'package:flutter/material.dart';
import 'package:glmap/glmap.dart';
import 'package:glsearch/glsearch.dart';

import 'common.dart';

/// What the list shows for a search result.
class _Place {
  _Place._(this.name, this.detail, this.point);

  factory _Place(GLMapVectorObject object, GLMapLocaleSettings locale) {
    final info = GLSearch.displayInfo(object, locale);
    info.category?.dispose();
    return _Place._(
      info.title?.asString() ?? 'Unnamed place',
      info.secondaryText?.asString() ?? '',
      object.point.toGeoPoint(),
    );
  }

  final String name, detail;
  final GLMapGeoPoint point;
}

class SearchDemo extends StatefulWidget {
  const SearchDemo({super.key});
  @override
  State<SearchDemo> createState() => _SearchDemoState();
}

class _SearchDemoState extends State<SearchDemo> {
  GLMapMarkerLayer? markers;
  GLMapVectorObjectList? markerObjects;
  GLMapMarkerStyleCollection? styles;
  GLMapVectorCascadeStyle? cascade;
  GLMapImage? selectedImage;

  final query = TextEditingController();
  GLMapController? map;
  GLSearchRequest? request;
  GLMapLocaleSettings? locale;
  StreamSubscription<GLMapGestureEvent>? taps;
  Timer? debounce;
  List<_Place> places = [];
  GLMapBitmap? pin, selectedPin;
  bool offline = true, loading = false;
  int generation = 0, selected = -1;
  String status = 'Search places or browse nearby restaurants';
  Future<void> search({bool autocomplete = false}) async {
    if (pin == null || !mounted) return;
    final token = ++generation;
    // A newer query supersedes the one that is still running.
    request?.cancel();
    setState(() => loading = true);
    final pending = request = GLSearchRequest(
      autocomplete
          ? GLSearchRequestType.autocomplete
          : GLSearchRequestType.search,
      query.text,
      center: podgorica,
      limit: 30,
      locales: locale!.localesOrder,
      categories: query.text.isEmpty ? const ['restaurant'] : null,
    );
    try {
      final found = await (offline
          ? pending.startOffline()
          : pending.startOnline());
      final result = <_Place>[];
      for (var n = 0; n < found.length; n++) {
        final object = found[n];
        result.add(_Place(object, locale!));
        object.dispose();
      }
      found.dispose();
      if (!mounted || token != generation) return;
      setState(() {
        places = result;
        selected = -1;
        status = '${places.length} results · ${offline ? 'offline' : 'online'}';
      });
      selectedImage?.hidden = true;
      final objects = GLMapVectorObject.createFromGeoJSON(
        pointGeoJson(result.map((p) => p.point).toList()),
      );
      final layer = markers;
      if (layer == null) {
        map!.add(
          markers = GLMapMarkerLayer(objects, cascade!, styles!, drawOrder: 3),
        );
      } else {
        layer.replace(objects);
      }
      markerObjects?.dispose();
      markerObjects = objects;
    } catch (error) {
      if (mounted && token == generation) {
        setState(() => status = describeError(error));
      }
    } finally {
      if (mounted && token == generation) setState(() => loading = false);
    }
  }

  Future<void> select(int index) async {
    if (index < 0 || index >= places.length) return;
    setState(() => selected = index);
    try {
      final image = selectedImage ??= centeredImage(selectedPin!, drawOrder: 4);
      image
        ..position = GLMapPoint.fromGeoPoint(places[index].point)
        ..hidden = false;
      map!
        ..add(image)
        ..animate((animation) {
          animation.flyToMode = GLFlyToMode.disabled;
          map!
            ..mapGeoCenter = places[index].point
            ..mapZoom = 16;
        });
    } catch (error) {
      if (mounted) setState(() => status = describeError(error));
    }
  }

  Future<void> ready(GLMapController controller) async {
    map = controller;
    locale = GLMapLocaleSettings(const ['en', 'native']);
    pin = await pinImage();
    selectedPin = await pinImage(Colors.red);
    if (!mounted) return;
    styles = GLMapMarkerStyleCollection()..addStyle('pin', pin!);
    cascade = GLMapVectorCascadeStyle.createStyle(markerStyle);
    taps = controller.onTap.listen((tap) async {
      try {
        var index = -1;
        var distance = 30.0;
        for (var i = 0; i < places.length; i++) {
          final point = controller.makeDisplayPointFromGeoPoint(
            places[i].point,
          );
          final d = (point - tap.point).distance;
          if (d < distance) {
            index = i;
            distance = d;
          }
        }
        if (index >= 0) await select(index);
      } catch (error) {
        if (mounted) setState(() => status = describeError(error));
      }
    });
    await search();
  }

  @override
  void dispose() {
    generation++;
    debounce?.cancel();
    request?.cancel();
    taps?.cancel();
    query.dispose();
    for (final GLNativeObject? object in [
      markers,
      selectedImage,
      markerObjects,
      styles,
      cascade,
      pin,
      selectedPin,
      locale,
    ]) {
      object?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Search')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: query,
              decoration: InputDecoration(
                hintText: 'Place or empty for restaurants',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: () => search(),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
              onSubmitted: (_) {
                debounce?.cancel();
                search();
              },
              onChanged: (_) {
                debounce?.cancel();
                debounce = Timer(
                  const Duration(milliseconds: 300),
                  () => search(autocomplete: true),
                );
              },
            ),
          ),
          SwitchListTile(
            title: const Text('Offline search'),
            subtitle: const Text('GLSearchRequest · bundled Montenegro'),
            value: offline,
            onChanged: (value) {
              setState(() => offline = value);
              debounce?.cancel();
              search();
            },
          ),
          Expanded(
            flex: 3,
            child: GLMap(
              initialCenter: podgorica,
              initialZoom: 13,
              onCreated: ready,
            ),
          ),
          SizedBox(
            height: 2,
            child: loading ? const LinearProgressIndicator(minHeight: 2) : null,
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(status, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            flex: 2,
            child: ListView.builder(
              itemCount: places.length,
              itemBuilder: (context, index) {
                final p = places[index];
                return ListTile(
                  selected: index == selected,
                  leading: const Icon(Icons.place_outlined),
                  title: Text(p.name),
                  subtitle: Text(p.detail),
                  onTap: () => select(index),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class POITapDemo extends StatefulWidget {
  const POITapDemo({super.key});
  @override
  State<POITapDemo> createState() => _POITapDemoState();
}

class _POITapDemoState extends MapDemoState<POITapDemo> {
  GLMapBalloon? balloon;
  late final textStyle = own(
    GLMapVectorStyle.createStyle('{text-color:#172B4D;font-size:15;}'),
  );
  late final locale = own(GLMapLocaleSettings(const ['en', 'native']));

  @override
  String get title => 'POI Tap';
  @override
  String get api => 'GLMapViewState + GLSearch · identify a visible label';
  @override
  double get zoom => 16;
  @override
  Future<void> ready(GLMapController controller) async {
    balloon = own(GLMapBalloon(8))
      ..setBackgroundImage(own(await balloonImage()), const EdgeInsets.all(20));
    message('Tap a map label');
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    final state = await map!.captureState();
    final object = GLSearch.mapObjectNearPoint(state, tap.point, 24);
    state.dispose();
    if (object == null) {
      message('No visible POI here');
      return;
    }
    final name = object.localizedName(locale)?.asString() ?? 'Unnamed place';
    final category = GLSearch.searchCategory(object);
    final kind = category?.localizedName(locale)?.asString() ?? '';
    final current = balloon!
      ..setText(
        name,
        textStyle,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      )
      ..position = object.point;
    map!.add(current);
    category?.dispose();
    object.dispose();
    message('$name\n$kind');
  }

  @override
  Widget controls() => button('Reset view', () async => flyTo(podgorica, 16));
}
