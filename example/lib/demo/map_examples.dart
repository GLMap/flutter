import 'package:flutter/material.dart';
import 'package:glmap/glmap.dart';

import 'area_downloads.dart';
import 'common.dart';

class OnlineMapDemo extends StatefulWidget {
  const OnlineMapDemo({super.key});
  @override
  State<OnlineMapDemo> createState() => _OnlineMapDemoState();
}

class _OnlineMapDemoState extends MapDemoState<OnlineMapDemo> {
  GLMapBalloon? balloon;
  GLMapBitmap? background;
  late final textStyle = own(
    GLMapVectorStyle.createStyle('{text-color:#172B4D;font-size:15;}'),
  );
  late final vector = own(GLMapVectorTileSource());
  late final osm = own(
    GLMapRasterTileSource(['https://tile.openstreetmap.org/{z}/{x}/{y}.png'])
      ..validZoomMask = (1 << 20) - 1
      ..attributionText = '© OpenStreetMap contributors',
  );

  @override
  String get title => 'Online Map';
  @override
  String get api => 'Online tiles · tap coordinates';
  bool online = true;
  bool raster = false;
  @override
  Future<void> ready(GLMapController controller) async {
    GLMapManager.tileDownloadingAllowed = online;
    controller.reloadTiles();
    background = own(await balloonImage());
  }

  @override
  Future<void> tapped(GLMapGestureEvent tap) async {
    final text =
        '${tap.geoPoint.lat.toStringAsFixed(5)}, ${tap.geoPoint.lon.toStringAsFixed(5)}';
    final current = balloon ??= own(GLMapBalloon(8))
      ..setBackgroundImage(background!, const EdgeInsets.all(20));
    current
      ..setText(
        text,
        textStyle,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      )
      ..position = GLMapPoint.fromGeoPoint(tap.geoPoint);
    map!.add(current);
    message(text);
  }

  @override
  Widget controls() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      button(raster ? 'GLMap Vector' : 'OSM Raster', () async {
        raster = !raster;
        map!
          ..base = raster ? osm : vector
          ..reloadTiles();
      }),
      SwitchListTile(
        title: const Text('Download visible tiles'),
        subtitle: const Text('Bundled Montenegro remains available offline'),
        value: online,
        onChanged: map == null
            ? null
            : (value) {
                setState(() => online = value);
                GLMapManager.tileDownloadingAllowed = value;
                map!.reloadTiles();
              },
      ),
    ],
  );
}

class DarkThemeDemo extends StatefulWidget {
  const DarkThemeDemo({super.key});
  @override
  State<DarkThemeDemo> createState() => _DarkThemeDemoState();
}

class _DarkThemeDemoState extends MapDemoState<DarkThemeDemo> {
  bool dark = true;
  @override
  String get title => 'Dark Theme';
  @override
  String get api => 'GLMapStyleParser · Theme option';
  Future<void> apply() async {
    final parser = GLMapStyleParser()
      ..setOptions(dark ? {'Theme': 'Dark'} : {});
    final style = parser.parseFromResources();
    final error = parser.error;
    parser.dispose();
    if (style == null) throw error!;
    map!
      ..setStyle(style)
      ..reloadTiles();
    style.dispose();
  }

  @override
  Future<void> ready(GLMapController controller) => apply();
  @override
  Widget controls() =>
      button(dark ? 'Use light theme' : 'Use dark theme', () async {
        setState(() => dark = !dark);
        await apply();
      });
}

class TerrainDemo extends StatefulWidget {
  const TerrainDemo({super.key});
  @override
  State<TerrainDemo> createState() => _TerrainDemoState();
}

class _TerrainDemoState extends MapDemoState<TerrainDemo> {
  double altitude = 1;
  bool hillshades = true, contours = true, slopes = false;
  AreaDownload? download;
  @override
  String get title => '3D Terrain';
  @override
  String get api => 'Altitude scale · hillshades · contours · slopes';
  Future<void> apply() async => map!
    ..altitudeScale = altitude
    ..drawHillshades = hillshades
    ..drawElevationLines = contours
    ..drawSlopes = slopes;
  @override
  Future<void> ready(GLMapController controller) async {
    controller
      ..mapGeoCenter = center
      ..mapZoom = 12
      ..mapPitch = 45;
    await apply();
    message('Download elevation for the terrain view.');
  }

  @override
  Widget controls() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Text('Height ×${altitude.toStringAsFixed(1)}'),
          Expanded(
            child: Slider(
              value: altitude,
              min: 0,
              max: 3,
              onChanged: (value) {
                setState(() => altitude = value);
              },
              onChangeEnd: (_) => run(apply),
            ),
          ),
        ],
      ),
      Wrap(
        spacing: 8,
        children: [
          FilterChip(
            label: const Text('Hillshades'),
            selected: hillshades,
            onSelected: (v) {
              setState(() => hillshades = v);
              run(apply);
            },
          ),
          FilterChip(
            label: const Text('Contours'),
            selected: contours,
            onSelected: (v) {
              setState(() => contours = v);
              run(apply);
            },
          ),
          FilterChip(
            label: const Text('Slopes'),
            selected: slopes,
            onSelected: (v) {
              setState(() => slopes = v);
              run(apply);
            },
          ),
          button('Download elevation', () async {
            download = AreaDownload(
              townBounds,
              dataSets: {GLMapInfoDataSet.elevation},
            );
            await download!.result;
            GLMapManager.tileDownloadingAllowed = false;
            map!.reloadTiles();
            message('Elevation ready');
          }),
        ],
      ),
    ],
  );
  @override
  void dispose() {
    download?.cancel();
    super.dispose();
  }
}

class FlyToDemo extends StatefulWidget {
  const FlyToDemo({super.key});
  @override
  State<FlyToDemo> createState() => _FlyToDemoState();
}

class _FlyToDemoState extends MapDemoState<FlyToDemo> {
  bool coast = false;
  @override
  String get title => 'Fly To';
  @override
  String get api => 'GLMapController.animate · flyToMode';
  @override
  Future<void> ready(GLMapController controller) async {
    message('Fly between Podgorica and the coast.');
  }

  @override
  Widget controls() =>
      button(coast ? 'Fly to Podgorica' : 'Fly to Kotor', () async {
        coast = !coast;
        flyTo(
          coast ? const GLMapGeoPoint(42.4247, 18.7712) : podgorica,
          coast ? 14 : 12,
        );
      });
}

class ZoomToBBoxDemo extends StatefulWidget {
  const ZoomToBBoxDemo({super.key});
  @override
  State<ZoomToBBoxDemo> createState() => _ZoomToBBoxDemoState();
}

class _ZoomToBBoxDemoState extends MapDemoState<ZoomToBBoxDemo> {
  bool country = false;
  @override
  String get title => 'Zoom to BBox';
  @override
  String get api => 'mapZoomForBBox · synchronous camera';
  @override
  Future<void> ready(GLMapController controller) async =>
      fit(bboxOf(townBounds));
  @override
  Widget controls() => Wrap(
    spacing: 8,
    children: [
      button('Fit Podgorica', () async => fit(bboxOf(townBounds))),
      button(
        'Fit Montenegro',
        () async => fit(
          bboxOf(
            const GLMapBounds(
              south: 41.85,
              west: 18.43,
              north: 43.57,
              east: 20.36,
            ),
          ),
        ),
      ),
      button('Read camera', () async {
        final center = map!.mapGeoCenter;
        message(
          '${center.lat.toStringAsFixed(4)}, ${center.lon.toStringAsFixed(4)} · zoom ${map!.mapZoom.toStringAsFixed(2)}',
        );
      }),
    ],
  );
}
