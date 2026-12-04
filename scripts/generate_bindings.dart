// Regenerates the JNI and Objective-C bindings of glmap_core, glmap, glsearch and glroute from the
// native SDK pinned in native-sdk.json: dart run scripts/generate_bindings.dart
import 'dart:convert';
import 'dart:io';

import 'package:ffigen/ffigen.dart' as ffi;
import 'package:jnigen/jnigen.dart' as jni;

final root = Directory.fromUri(Platform.script.resolve('../'));

Future<void> run(String executable, List<String> arguments) async {
  final result = await Process.run(executable, arguments);
  if (result.exitCode != 0) {
    throw ProcessException(executable, arguments, '${result.stderr}');
  }
}

Future<void> download(Uri url, File target) async {
  stdout.writeln('Downloading $url');
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    await target.parent.create(recursive: true);
    await response.pipe(target.openWrite());
  } finally {
    client.close();
  }
}

/// Class jars and framework slices of the pinned SDK, from GLMAP_SDK_DIR or a download cache.
class NativeSdk {
  NativeSdk(this.jars, this.frameworks);
  final Map<String, File> jars;
  final Map<String, Directory> frameworks;

  static Future<NativeSdk> prepare() async {
    final pin = jsonDecode(
      File('${root.path}/native-sdk.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final local = Platform.environment['GLMAP_SDK_DIR'];
    final version = local == null
        ? pin['releaseVersion'] as String
        : (jsonDecode(File('$local/sdk.json').readAsStringSync())
                  as Map<String, dynamic>)['version']
              as String;
    final cache = Directory(
      '${root.path}/.dart_tool/glmap_native_sdk/$version',
    );
    final jars = <String, File>{};
    for (final module in ['glmapcore', 'glmap', 'glsearch', 'glroute']) {
      final jar = File('${cache.path}/$module/classes.jar');
      if (!jar.existsSync()) {
        final aar = File('${cache.path}/$module.aar');
        final path = 'globus/$module/$version/$module-$version.aar';
        if (local != null) {
          await aar.parent.create(recursive: true);
          await File('$local/maven/$path').copy(aar.path);
        } else {
          await download(Uri.parse('${pin['androidRepository']}/$path'), aar);
        }
        await run('unzip', [
          '-oq',
          aar.path,
          'classes.jar',
          '-d',
          jar.parent.path,
        ]);
        await aar.delete();
      }
      jars[module] = jar;
    }
    final frameworks = <String, Directory>{};
    String? manifest;
    for (final module in ['GLMapCore', 'GLMap', 'GLSearch', 'GLRoute']) {
      final bundle = local != null
          ? Directory('$local/ios/$module.xcframework')
          : Directory('${cache.path}/$module.xcframework');
      if (!bundle.existsSync()) {
        manifest ??= await _swiftManifest(pin);
        final target = RegExp(
          '\\.binaryTarget\\(\\s*name: "$module",\\s*url: "([^"]+)",\\s*checksum: "([0-9a-f]+)"',
        ).firstMatch(manifest)!;
        final archive = File('${cache.path}/$module.zip');
        await download(Uri.parse(target[1]!), archive);
        final sum = await Process.run('shasum', ['-a', '256', archive.path]);
        if (!'${sum.stdout}'.startsWith(target[2]!)) {
          throw StateError('Checksum mismatch for ${target[1]}');
        }
        final framework = '$module.xcframework/ios-arm64/$module.framework';
        await run('unzip', [
          '-oq',
          archive.path,
          '$framework/Headers/*',
          '$framework/Modules/*',
          '-d',
          cache.path,
        ]);
        await archive.delete();
      }
      frameworks[module] = Directory('${bundle.path}/ios-arm64');
    }
    return NativeSdk(jars, frameworks);
  }

  static Future<String> _swiftManifest(Map<String, dynamic> pin) async {
    final repository = Uri.parse(pin['swiftPackage'] as String);
    final path = repository.path.replaceFirst(RegExp(r'\.git$'), '');
    final file = File(
      '${Directory.systemTemp.createTempSync('glmap').path}/Package.swift',
    );
    await download(
      Uri.https(
        'raw.githubusercontent.com',
        '$path/${pin['swiftPackageRevision']}/Package.swift',
      ),
      file,
    );
    return file.readAsStringSync();
  }
}

/// Nested classes the wrappers never touch.
const hiddenClasses = [
  r'globus.glmap.GLMapManager$',
  r'globus.glmap.GLMapInfo$',
  r'globus.glmap.GLMapVectorCascadeStyle$',
  r'globus.glmap.GeometryBuilder$',
  r'globus.glmap.GLMapViewRenderer$HardwareBufferCaptureCallback',
  r'globus.glmap.GLMapViewRenderer$ScreenCaptureRawCallback',
  r'globus.glmap.GLMapViewRenderer$Renderer',
  r'globus.glsearch.GLSearch$',
  r'globus.glsearch.GLSearchRequest$',
  r'globus.glroute.GLRoute$',
  r'globus.glroute.GLRouteManeuver$',
  r'globus.glroute.GLRoutePoint$',
  r'globus.glroute.GLRouteRequest$',
  r'globus.glroute.GLRouteElevation$',
  r'android.graphics.Bitmap$',
];

/// Keeps only the listed members of the listed classes; other classes keep all members.
final class MemberFilter extends jni.Visitor {
  MemberFilter(this.allowed, this.blocked) : super.base();
  final Map<String, Set<String>> allowed, blocked;
  String _type = '';

  @override
  void visitClass(jni.ClassDecl c) {
    _type = c.binaryName;
    if (hiddenClasses.any(_type.startsWith)) c.isIncluded = false;
  }

  @override
  void visitMethod(jni.Method method) {
    if (!method.isIncluded) return;
    method.isIncluded = _keep(method.originalName);
  }

  @override
  void visitField(jni.Field field) {
    if (!field.isIncluded) return;
    field.isIncluded = _keep(field.originalName);
  }

  bool _keep(String member) =>
      (allowed[_type]?.contains(member) ?? true) &&
      !(blocked[_type]?.contains(member) ?? false);
}

Future<void> generateJni({
  required String package,
  required List<File> jars,
  required List<String> classes,
  List<String> sourcePackages = const [],
  Map<String, Set<String>> allowed = const {},
  Map<String, Set<String>> blocked = const {},
}) async {
  final sdk =
      Platform.environment['ANDROID_HOME'] ??
      Platform.environment['ANDROID_SDK_ROOT'];
  if (sdk == null) throw StateError('Set ANDROID_HOME to the Android SDK');
  await jni.JniGenerator(
    input: jni.Input(
      sourcePath: [
        for (final name in [package, ...sourcePackages])
          Uri.directory('${root.path}/packages/$name/android/src/main/java'),
      ],
      classPath: [
        for (final jar in jars) jar.uri,
        Uri.file('$sdk/platforms/android-36/android.jar'),
      ],
      classes: classes,
    ),
    output: jni.Output(
      dart: jni.DartOutput(
        path: Uri.file(
          '${root.path}/packages/$package/lib/src/android/bindings.g.dart',
        ),
        structure: jni.OutputStructure.singleFile,
      ),
      generateStubs: true,
      preamble: '// ignore_for_file: prefer_initializing_formals',
    ),
    visitors: [MemberFilter(allowed, blocked)],
  ).generate();
}

Future<void> generateObjC({
  required String package,
  required String target,
  required List<Directory> frameworks,
  required Set<String> interfaces,
  Map<String, Set<String>> methods = const {},
  Map<String, Set<String>> hiddenMethods = const {},
  Set<String> functions = const {},
  Set<String> enums = const {},
}) async {
  final sysroot = (await Process.run('xcrun', [
    '--sdk',
    'iphoneos',
    '--show-sdk-path',
  ])).stdout.toString().trim();
  final resources = (await Process.run('xcrun', [
    'clang',
    '-print-resource-dir',
  ])).stdout.toString().trim();
  final sources = root.uri.resolve(
    'packages/$package/ios/$package/Sources/$target/',
  );
  await ffi.FfiGenerator(
    input: ffi.Input(
      entryPoints: [sources.resolve('include/$target.h')],
      compilerOptions: [
        '-x',
        'objective-c',
        '-isysroot',
        sysroot,
        '-resource-dir',
        resources,
        '-target',
        'arm64-apple-ios16.4',
        for (final framework in frameworks) '-F${framework.path}',
      ],
    ),
    objectiveC: const ffi.ObjectiveC(),
    output: ffi.Output(
      dart: ffi.DartOutput(
        path: root.uri.resolve('packages/$package/lib/src/ios/bindings.g.dart'),
      ),
      objectiveCFile: sources.resolve('${target}Bindings.g.m'),
    ),
    visitors: [
      ffi.Visitor(
        objCInterface: (node) {
          node.includeCategories = false;
          if (interfaces.contains(node.originalName)) node.isIncluded = true;
        },
        objCMethod: (node) {
          final allowed = methods[node.parent.originalName];
          if (allowed != null) {
            node.isIncluded = allowed.contains(node.originalName);
          }
          if (hiddenMethods[node.parent.originalName]?.contains(
                node.originalName,
              ) ??
              false) {
            node.isIncluded = false;
          }
        },
        struct: (node) {
          if (node.originalName.startsWith('GL')) node.isIncluded = true;
        },
        enumClass: (node) {
          node.silenceWarning = true;
          if (enums.contains(node.originalName)) node.isIncluded = true;
        },
        func: (node) {
          if (functions.contains(node.originalName)) node.isIncluded = true;
        },
      ),
    ],
  ).generate();
}

Future<void> main() async {
  final sdk = await NativeSdk.prepare();
  final core = sdk.jars['glmapcore']!;
  final map = sdk.jars['glmap']!;
  final search = sdk.jars['glsearch']!;
  final route = sdk.jars['glroute']!;
  final coreFramework = sdk.frameworks['GLMapCore']!;
  final mapFramework = sdk.frameworks['GLMap']!;
  final searchFramework = sdk.frameworks['GLSearch']!;
  final routeFramework = sdk.frameworks['GLRoute']!;

  await generateJni(
    package: 'glmap_core',
    jars: [core],
    classes: [
      'software.globus.flutter.core.GLMapCoreNative',
      'globus.glmap.GLNativeObject',
      'globus.glmap.GLMapError',
      'globus.glmap.GLMapManager',
      'globus.glmap.GLMapInfo',
      'globus.glmap.GLMapDownloadTask',
      'globus.glmap.MapPoint',
      'globus.glmap.MapGeoPoint',
      'globus.glmap.GLMapBBox',
      'globus.glmap.GLMapValue',
      'globus.glmap.GLMapVectorObject',
      'globus.glmap.GLMapVectorObjectList',
      'globus.glmap.GLMapVectorLine',
      'globus.glmap.GLMapVectorPolygon',
      'globus.glmap.GeometryBuilder',
      'globus.glmap.GLMapTrackData',
      'globus.glmap.GLMapVectorStyle',
      'globus.glmap.GLMapVectorCascadeStyle',
      'globus.glmap.GLMapStyleParser',
      'globus.glmap.GLMapLocaleSettings',
      'globus.glmap.GLMapViewState',
      'android.graphics.Bitmap',
      'android.graphics.PointF',
    ],
    allowed: {
      'android.graphics.Bitmap': {'getWidth', 'getHeight', 'recycle'},
      'globus.glmap.GLMapManager': {
        'SetTileDownloadingAllowed',
        'GetTileDownloadingAllowed',
        'SetTileRefreshTimeInterval',
        'GetTileRefreshTimeInterval',
        'GetCachedMapList',
        'GetMapWithID',
        'MapsAtPoint',
        'SortMaps',
        'DownloadDataSets',
        'DeleteDataSets',
        'getDownloadTasks',
        'CancelAllDownloads',
        'AddDataSet',
        'RemoveDataSet',
        'CancelDownloadTask',
        'GetVectorTileCacheSize',
        'DropVectorTileCache',
        'GetElevationCacheSize',
        'DropElevationCache',
        'VectorTilesAtBBox',
        'NotCachedVectorTilesAtBBox',
        'ElevationAtPoint',
      },
      'globus.glmap.GLMapInfo': {
        'getMapID',
        'getIsoCode',
        'getLocation',
        'getLocalizedName',
        'getParent',
        'getSubMaps',
        'isCollection',
        'getState',
        'hasState',
        'dataSetsWithState',
        'getSizeOnServer',
        'getSizeOnDisk',
        'getTempSize',
        'distanceFromBorder',
        'getPolygons',
      },
    },
    blocked: {
      'globus.glmap.GLMapValue': {'getSpanned'},
      'globus.glmap.GLMapVectorObject': {
        'createFromGeoJSONStreamOrError',
        'createFromGeoJSONStreamOrThrow',
      },
      'globus.glmap.GLMapVectorCascadeStyle': {'setTintFunction'},
      'globus.glmap.GeometryBuilder': {'addLine', 'addLineCb', 'addGeoLine'},
      'globus.glmap.GLMapTrackData': {
        '<init>',
        'setPointData',
        'setPointDataGeo',
      },
      'globus.glmap.GLMapStyleParser': {'parseNextBuffer'},
    },
  );
  await generateJni(
    package: 'glmap',
    sourcePackages: ['glmap_core'],
    jars: [map, core],
    classes: [
      'software.globus.flutter.glmap.GLMapFlutterView',
      'software.globus.flutter.glmap.GLMapFlutterRasterTileSource',
      'software.globus.flutter.glmap.GLMapNative',
      'globus.glmap.GLMapViewRenderer',
      'globus.glmap.GLMapAnimation',
      'globus.glmap.GLMapDrawObject',
      'globus.glmap.GLMapDrawable',
      'globus.glmap.GLMapImage',
      'globus.glmap.GLMapLabel',
      'globus.glmap.GLMapBalloon',
      'globus.glmap.GLMapLineArrow',
      'globus.glmap.GLMapScaleRuler',
      'globus.glmap.GLMapVectorLayer',
      'globus.glmap.GLMapTrack',
      'globus.glmap.GLMapMarkerLayer',
      'globus.glmap.GLMapMarkerStyleCollection',
      'globus.glmap.GLMapMarkerImage',
      'globus.glmap.GLMapTileSource',
      'globus.glmap.GLMapVectorTileSource',
      'globus.glmap.GLMapRasterTileSource',
      'globus.glmap.MapPoint',
      'globus.glmap.MapGeoPoint',
      'globus.glmap.GLMapBBox',
      'android.graphics.PointF',
      'android.graphics.Rect',
      'java.lang.Runnable',
    ],
    allowed: {
      'globus.glmap.MapPoint': {'<init>', 'x', 'y'},
      'globus.glmap.MapGeoPoint': {'<init>', 'lat', 'lon'},
      'globus.glmap.GLMapBBox': {
        '<init>',
        'origin_x',
        'origin_y',
        'size_x',
        'size_y',
      },
      'android.graphics.PointF': {'<init>', 'x', 'y'},
      'android.graphics.Rect': {'<init>', 'left', 'top', 'right', 'bottom'},
    },
    blocked: {
      'globus.glmap.GLMapViewRenderer': {
        'setSurface',
        'destroySurface',
        'attachToTextureView',
        'attachToSurfaceView',
        'surfaceChanged',
        'surfaceCreated',
        'surfaceDestroyed',
        'surfaceRedrawNeededAsync',
        'surfaceRedrawNeeded',
        'onSurfaceTextureAvailable',
        'onSurfaceTextureSizeChanged',
        'onSurfaceTextureDestroyed',
        'onSurfaceTextureUpdated',
        'captureFrame',
        'crashNDK',
        'crashNDK2',
        'attachedView',
      },
      'globus.glmap.GLMapMarkerStyleCollection': {
        'setDataCallback',
        'setMarkerStyle',
        'setMarkerText',
      },
      'globus.glmap.GLMapRasterTileSource': {
        '<init>',
        'urlForTilePos',
        'bitmapForTilePos',
      },
    },
  );

  await generateJni(
    package: 'glsearch',
    jars: [search, core],
    classes: [
      'software.globus.flutter.glsearch.GLSearchNative',
      'globus.glsearch.GLSearch',
      'globus.glsearch.GLSearchRequest',
      'globus.glsearch.GLSearchFilter',
      'globus.glsearch.GLSearchCategories',
      'globus.glsearch.GLSearchCategory',
      'globus.glsearch.GLSearchDisplayInfo',
      'globus.glmap.MapPoint',
      'globus.glmap.GLMapBBox',
    ],
    allowed: {
      'globus.glmap.MapPoint': {'<init>', 'x', 'y'},
      'globus.glmap.GLMapBBox': {
        '<init>',
        'origin_x',
        'origin_y',
        'size_x',
        'size_y',
      },
      'globus.glsearch.GLSearch': {
        '<init>',
        'ParseFromJSON',
        'toJSON',
        'setTiles',
        'setLocaleSettings',
        'getLimit',
        'setLimit',
        'getCenter',
        'setCenter',
        'getBBox',
        'setBBox',
        'addFilter',
        'getNeedEnclosingAreas',
        'setNeedEnclosingAreas',
        'getObjectTypes',
        'setObjectTypes',
        'search',
        'cancel',
        'MapObjectNearPoint',
        'GetGeometryKind',
        'LoadMergedRelationLines',
        'LoadRelationStops',
        'VisiblePolygonFragments',
        'GetSearchCategory',
        'GetDisplayInfo',
        'FillSearchCategory',
        'GetAddress',
        'LocalizedAddressNames',
        'SplitByWords',
      },
      'globus.glsearch.GLSearchRequest': {'cancel'},
      'globus.glsearch.GLSearchFilter': {
        'createWithQueryAndTag',
        'createWithCategory',
        'addTagHash',
        'addTag',
        'getMatchType',
        'setMatchType',
      },
      'globus.glsearch.GLSearchCategories': {
        'getShared',
        'getTop',
        'getStartedWith',
        'findByName',
        'findByIdentifier',
        'findByIconName',
      },
      'globus.glsearch.GLSearchCategory': {
        'localizedName',
        'getIconName',
        'getIdentifier',
        'getParent',
        'getChildren',
        'getRefObject',
        'fillObjectCategory',
      },
      'globus.glsearch.GLSearchDisplayInfo': {
        'title',
        'secondaryText',
        'types',
        'category',
      },
    },
  );

  await generateJni(
    package: 'glroute',
    jars: [route, core],
    classes: [
      'software.globus.flutter.glroute.GLRouteNative',
      'globus.glroute.GLRoute',
      'globus.glroute.GLRouteRequest',
      'globus.glroute.GLRoutePoint',
      'globus.glroute.GLRouteManeuver',
      'globus.glroute.GLRouteTracker',
      'globus.glroute.GLRouteElevation',
      'globus.glroute.GLRouteBuilder',
      'globus.glroute.CostingOptions',
      'globus.glmap.MapPoint',
      'globus.glmap.GLMapBBox',
    ],
    allowed: {
      'globus.glmap.MapPoint': {'x', 'y'},
      'globus.glmap.GLMapBBox': {'origin_x', 'origin_y', 'size_x', 'size_y'},
      'globus.glroute.GLRoute': {
        'getTargetPointsCount',
        'getTargetPoint',
        'getTrackData',
        'getLanguage',
        'getLength',
        'getDuration',
        'getLegsCount',
        'getLengthOfLeg',
        'getDurationOfLeg',
        'getManeuvers',
        'getBBox',
        'getHeightData',
        'getAlternates',
        'ParseFromJSON',
        'toJSON',
        'getNextShortInstruction',
        'getApproachAlert',
      },
      'globus.glroute.GLRouteRequest': {
        'cancel',
        'setRequestID',
        'setModeWithDefaultOptions',
        'setAutoWithOptions',
        'setBicycleWithOptions',
        'setPedestrianWithOptions',
        'setStraightWithOptions',
        'setBusWithOptions',
        'setBikeshareWithOptions',
        'setTruckWithOptions',
        'setTaxiWithOptions',
        'setMotorScooterWithOptions',
        'setMotorcycleWithOptions',
        'setOptimize',
        'getOptimize',
        'getMode',
        'setUnitSystem',
        'getUnitSystem',
        'setLocale',
        'getLocale',
        'getJson',
        'setAlternates',
        'getAlternates',
      },
      'globus.glroute.GLRoutePoint': {
        'lat',
        'lon',
        'heading',
        'type',
        'originalIndex',
      },
      'globus.glroute.GLRouteManeuver': {
        'getType',
        'getIndex',
        'getLength',
        'getTime',
        'getInstruction',
        'getStartPoint',
        'getEndPoint',
        'getRoundaboutExitCount',
        'getLine',
        'getLineStartIndex',
        'getLineEndIndex',
        'getLanesCount',
        'getTurnDirectionsAtLane',
        'getValidTurnAtLane',
        'getActiveTurnAtLane',
      },
      'globus.glroute.GLRouteTracker': {
        'updateLocation',
        'getDistanceToNextManeuver',
        'getDistanceToLastPoint',
        'getRemainingDistance',
        'getDistanceFromRoute',
        'isOnRoute',
        'getRemainingDuration',
        'getBearingAngleOnRoute',
        'getLocationOnRoute',
        'getProgressIndex',
        'getCurrentTargetPointIndex',
        'setCurrentTargetPointIndex',
        'setCurrentRoute',
        'getCurrentRoute',
        'didPassRoute',
      },
      'globus.glroute.GLRouteElevation': {
        'cancelRequest',
        'getMin',
        'getMax',
        'getHeightAtIndex',
      },
      'globus.glroute.GLRouteBuilder': {
        'setLanguage',
        'setManeuverTime',
        'setManeuverInstruction',
        'addLane',
        'build',
      },
      // The option classes are plain fields; their JSON form stays inside the SDK.
      'globus.glroute.CostingOptions': {},
    },
    blocked: {
      for (final options in [
        'Penalties',
        'Road',
        'Vehicle',
        'Auto',
        'Truck',
        'Bicycle',
        'MotorScooter',
        'Motorcycle',
        'Pedestrian',
        'Straight',
      ])
        'globus.glroute.CostingOptions\$$options': {'write'},
    },
  );

  const values = <String>{
    'GLMapPointMakeFromGeoCoordinates',
    'GLMapGeoPointFromMapPoint',
    'GLMapDistanceBetweenPoints',
    'GLMapBearingBetweenPoints',
    'GLMapDistanceBetweenGeoPoints',
    'GLMapBearingBetweenGeoPoints',
    'GLMapBBoxDistanceToPoint',
  };
  await generateObjC(
    package: 'glmap_core',
    target: 'GLMapCoreNative',
    frameworks: [coreFramework],
    interfaces: {
      'GLMapCoreNative',
      'GLMapManager',
      'GLMapInfo',
      'GLMapDownloadTask',
      'GLMapTagsContainer',
      'GLMapValue',
      'GLMapVectorObject',
      'GLMapVectorObjectArray',
      'GLMapVectorPoint',
      'GLMapVectorLine',
      'GLMapVectorPolygon',
      'GeometryBuilder',
      'GLMapTrackData',
      'GLMapVectorStyle',
      'GLMapVectorCascadeStyle',
      'GLMapStyleParser',
      'GLMapLocaleSettings',
      'GLMapViewState',
    },
    methods: {
      'GLMapManager': {
        'sharedManager',
        'tileDownloadingAllowed',
        'setTileDownloadingAllowed:',
        'tileRefreshTimeInterval',
        'setTileRefreshTimeInterval:',
        'cachedMapList',
        'cachedMaps',
        'mapsAtPoint:',
        'sortMaps:fromPoint:',
        'updateMapListWithCompletionBlock:',
        'downloadDataSets:forMap:withCompletionBlock:',
        'deleteDataSets:forMap:',
        'downloadTasksForMap:dataSets:',
        'cancelAllDownloads',
        'removeDataSet:path:',
        'downloadDataSet:path:bbox:progress:completion:',
        'cancelDownload:',
        'vectorTileCacheSize',
        'elevationCacheSize',
        'dropVectorTileCache',
        'dropElevationCache',
        'vectorTilesAtBBox:',
        'notCachedVectorTilesAtBBox:',
        'elevationAtPoint:',
      },
      'GLMapInfo': {
        'mapID',
        'isoCode',
        'location',
        'localizedName:',
        'parent',
        'subMaps',
        'isCollection',
        'stateForDataSet:',
        'hasState:inDataSets:',
        'dataSetsWithState:',
        'sizeOnServerForDataSets:',
        'sizeOnDiskForDataSets:',
        'tempSizeForDataSets:',
        'distanceFromBorder:',
        'getPolygons',
      },
      'GLMapDownloadTask': {
        'error',
        'isCancelled',
        'speed',
        'downloaded',
        'total',
        'map',
        'dataSet',
        'serverID',
        'cancel',
      },
      'GLMapValue': {'initWithString:', 'asString', 'asFloat'},
      'GLMapVectorStyle': {'createStyle:error:'},
      'GLMapVectorCascadeStyle': {'allIconNames'},
    },
    functions: values,
    enums: {
      'GLMapVectorObjectType',
      'GLUnitSystem',
      'GLMapInfoDataSet',
      'GLMapInfoState',
    },
  );
  await generateObjC(
    package: 'glsearch',
    target: 'GLSearchFlutterNative',
    frameworks: [coreFramework, searchFramework],
    interfaces: {
      'GLSearchFlutterNative',
      'GLSearch',
      'GLSearchRequest',
      'GLSearchFilter',
      'GLSearchCategories',
      'GLSearchCategory',
    },
    enums: {'GLSearchRequestType', 'GLSearchMatchType', 'GLSearchAddressStyle'},
    methods: {
      'GLSearch': {
        'alloc',
        'init',
        'initFromJSON:',
        'toJSON',
        'setTiles:',
        'setLocaleSettings:',
        'addFilter:',
        'limit',
        'setLimit:',
        'center',
        'setCenter:',
        'bbox',
        'setBbox:',
        'needEnclosingAreas',
        'setNeedEnclosingAreas:',
        'objectTypes',
        'setObjectTypes:',
        'search',
        'searchAsyncWithCompletionBlock:',
        'cancel',
        'splitByWords:',
        'nearestToPoint:maxDistance:withFilters:',
        'findRelationNearPoint:osmID:',
      },
      'GLSearchRequest': {
        'alloc',
        'initWithType:text:',
        'setLocales:',
        'setLimit:',
        'setCenter:',
        'setVisibleArea:',
        'setCategories:',
        'startOnlineWithCompletion:',
        'startOfflineWithCompletion:',
        'cancel:',
      },
      'GLSearchFilter': {
        'alloc',
        'initWithCategory:',
        'addTagHash:',
        'addTag:',
        'matchType',
        'setMatchType:',
      },
      'GLSearchCategories': {
        'sharedCategories',
        'top',
        'startedWith:localeSettings:',
        'findByName:',
        'findByIdentifier:',
        'findByIconName:',
        'fillCategories:',
      },
      'GLSearchCategory': {
        'localizedName:',
        'iconName',
        'identifier',
        'children',
        'parent',
        'refObject',
        'fillObjectCategory:',
      },
    },
  );
  await generateObjC(
    package: 'glroute',
    target: 'GLRouteFlutterNative',
    frameworks: [coreFramework, routeFramework],
    interfaces: {
      'GLRouteFlutterNative',
      'GLRoute',
      'GLRouteRequest',
      'GLRouteManeuver',
      'GLRouteTracker',
      'GLRouteElevation',
      'GLRouteBuilder',
    },
    enums: {
      'GLRouteMode',
      'GLUnitSystem',
      'GLManeuverType',
      'GLRoutePointType',
      'GLRouteBikeType',
      'GLRoutePedestrianType',
      'GLRouteTurnLaneMask',
    },
    methods: {
      'GLRoute': {
        'alloc',
        'initWithJSON:',
        'trackDataWithColor:',
        'targetPointAtIndex:',
        'targetPointsCount',
        'lengthOfLeg:',
        'durationOfLeg:',
        'legsCount',
        'length',
        'duration',
        'bbox',
        'numberOfPoints',
        'getApproachAlert:distance:',
        'maneuvers',
        'language',
        'heightData',
        'alternates',
        'toJSON',
      },
      'GLRouteRequest': {
        'alloc',
        'init',
        'startOnlineWithCompletion:',
        'startOfflineWithConfig:completion:',
        'cancel:',
        'addPoint:',
        'addExcludeLocation:',
        'addExcludePolygon:count:',
        'setRequestID:',
        'setModeWithDefaultOptions:',
        'setAutoWithOptions:',
        'setBicycleWithOptions:',
        'setPedestrianWithOptions:',
        'setBusWithOptions:',
        'setBikeshareWithOptions:',
        'setTruckWithOptions:',
        'setTaxiWithOptions:',
        'setMotorScooterWithOptions:',
        'setMotorcycleWithOptions:',
        'optimize',
        'setOptimize:',
        'mode',
        'unitSystem',
        'setUnitSystem:',
        'setLocale:',
        'alternates',
        'setAlternates:',
      },
      'GLRouteManeuver': {
        'type',
        'startPoint',
        'endPoint',
        'index',
        'roundaboutExitCount',
        'line',
        'lineStartIndex',
        'lineEndIndex',
        'lanesCount',
        'turnDirectionsAtLane:',
        'validTurnAtLane:',
        'activeTurnAtLane:',
        'shortInstruction',
        'transitionInstruction',
        'verbalPreTransitionInstruction',
        'verbalTransitionInstruction',
        'verbalPostTransitionInstruction',
        'length',
        'time',
      },
      'GLRouteTracker': {
        'alloc',
        'initWithRoutes:currentRoute:',
        'updateLocation:userBearing:',
        'didPassPoint:maxDistance:',
        'didPassRoute:',
        'bboxForSegment:',
        'onRoute',
        'currentRoute',
        'setCurrentRoute:',
        'locationOnRoute',
        'progressIndex',
        'distanceFromRoute',
        'bearingAngleOnRoute',
        'distanceToNextManeuver',
        'distanceToLastPoint',
        'currentTargetPointIndex',
        'setCurrentTargetPointIndex:',
        'nextShortInstruction',
        'remainingDistance',
        'remainingDuration',
      },
      'GLRouteElevation': {
        'requestHeightForRoute:completionBlock:',
        'requestOfflineHeightForRoute:allowPartial:completionBlock:',
        'cancelRequest:',
        'min',
        'max',
      },
      'GLRouteBuilder': {
        'alloc',
        'init',
        'setLanguage:',
        'addTargetPoint:',
        'addManeuver:points:heights:numberOfPoints:',
        'addLine:',
        'setManeuverTime:',
        'setManeuverShortInstruction:',
        'setManeuverTransitionInstruction:',
        'setManeuverVerbalPreTransitionInstruction:',
        'setManeuverVerbalTransitionInstruction:',
        'setManeuverVerbalPostTransitionInstruction:',
        'addLane:valid:active:',
        'build',
      },
    },
  );
  await generateObjC(
    package: 'glmap',
    target: 'GLMapFlutterNative',
    frameworks: [coreFramework, mapFramework],
    interfaces: {
      'GLMapFlutterView',
      'GLMapFlutterRasterTileSource',
      'GLMapFlutterNative',
      'GLMapView',
      'GLMapAnimation',
      'GLMapDrawObject',
      'GLMapDrawable',
      'GLMapImage',
      'GLMapLabel',
      'GLMapBalloon',
      'GLMapLineArrow',
      'GLMapScaleRuler',
      'GLMapVectorLayer',
      'GLMapTrackLayer',
      'GLMapTrack',
      'GLMapMarkerLayer',
      'GLMapMarkerStyleCollection',
      'GLMapTileSource',
      'GLMapVectorTileSource',
      'GLMapRasterTileSource',
    },
    enums: {
      'GLMapTransitionFunction',
      'GLFlyToMode',
      'GLMapTransformMode',
      'GLMapPlacement',
      'GLMapTileState',
      'GLMapDrawObjectUpdateResult',
    },
    hiddenMethods: {
      'GLMapView': {
        'tapGestureBlock',
        'setTapGestureBlock:',
        'longPressGestureBlock',
        'setLongPressGestureBlock:',
        'panGestureBlock',
        'setPanGestureBlock:',
        'visibleMapInsetsProvider',
        'setVisibleMapInsetsProvider:',
        'captureFrameIntoPixelBuffer:',
        'touchesView',
        'setTouchesView:',
      },
    },
    methods: {
      'UIView': {},
      'UIResponder': {},
      'GLMapTrackLayer': {'drawOnTopOfText', 'setDrawOnTopOfText:'},
      'GLMapMarkerStyleCollection': {
        'alloc',
        'init',
        'addStyleWithImage:',
        'setStyleName:forStyleIndex:',
      },
      'GLMapRasterTileSource': {
        'tileRefreshTimeInterval',
        'setTileRefreshTimeInterval:',
        'validZoomMask',
        'setValidZoomMask:',
        'overzoom',
        'setOverzoom:',
        'opacity',
        'setOpacity:',
        'tileSize',
        'setTileSize:',
        'attributionText',
        'setAttributionText:',
        'cacheSize',
        'dropCache',
      },
    },
  );
}
