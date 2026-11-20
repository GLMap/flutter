import 'dart:async';
import 'dart:io';

import 'package:glmap/glmap.dart';
import 'package:path_provider/path_provider.dart';

import 'common.dart' show GeoBounds, bboxOf;

// The demos keep downloaded areas in the application's files. A finished file is
// named after its bounds, so the areas can be registered again on the next start.
const _extensions = ['vmtar', 'navtar', 'eletar'];

Future<Directory> _areaDirectory() async {
  final root = await getApplicationSupportDirectory();
  return Directory('${root.path}/glmap-areas').create(recursive: true);
}

// The SDK rejects a file that is registered already, so replace the registration.
void _register(GLMapInfoDataSet dataSet, File file, GLMapBBox bbox) {
  GLMapManager.removeDataSet(dataSet, file.path);
  GLMapManager.addDataSet(dataSet, file.path, bbox: bbox);
}

/// Registers the areas downloaded in earlier runs. Call it after `GLMapManager.initialize`.
Future<void> restoreAreas() async {
  await for (final entry in (await _areaDirectory()).list()) {
    final name = entry.uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    if (entry is! File || dot < 0) continue;
    final dataSet = _extensions.indexOf(name.substring(dot + 1));
    final bounds = [
      for (final part in name.substring(0, dot).split('_'))
        double.tryParse(part) ?? double.nan,
    ];
    // Unfinished downloads have another extension and are skipped.
    if (dataSet < 0 || bounds.length != 4 || !bounds.every((v) => v.isFinite)) {
      continue;
    }
    _register(
      GLMapInfoDataSet.values[dataSet],
      entry,
      bboxOf(
        GeoBounds(
          south: bounds[0],
          west: bounds[1],
          north: bounds[2],
          east: bounds[3],
        ),
      ),
    );
  }
}

/// Progress of one data set of an [AreaDownload].
class AreaProgress {
  const AreaProgress(
    this.dataSet,
    this.downloaded,
    this.total, {
    this.finished = false,
    this.error,
  });
  final GLMapInfoDataSet dataSet;
  final int downloaded, total;
  final bool finished;
  final String? error;
}

/// Downloads data sets of an area, keeps them in the application's files and registers them with the SDK.
class AreaDownload {
  AreaDownload(
    GeoBounds bounds, {
    Set<GLMapInfoDataSet> dataSets = GLMapInfoDataSet.all,
  }) {
    result = _run(bounds, dataSets);
    // A caller that only follows the progress does not have to handle the result.
    result.ignore();
  }

  final _progress = StreamController<AreaProgress>.broadcast();
  final _downloads = <GLMapDataSetDownload>[];
  bool _cancelled = false;

  /// Completes when every data set is registered; fails with the first error.
  late final Future<void> result;

  Stream<AreaProgress> get progress => _progress.stream;

  void cancel() {
    _cancelled = true;
    for (final download in _downloads) {
      download.cancel();
    }
  }

  Future<void> _run(GeoBounds bounds, Set<GLMapInfoDataSet> dataSets) async {
    try {
      final directory = await _areaDirectory();
      await Future.wait([
        for (final dataSet in dataSets) _download(directory, bounds, dataSet),
      ]);
    } finally {
      await _progress.close();
    }
  }

  Future<void> _download(
    Directory directory,
    GeoBounds bounds,
    GLMapInfoDataSet dataSet,
  ) async {
    final bbox = bboxOf(bounds);
    final file = File(
      '${directory.path}/${bounds.south}_${bounds.west}_${bounds.north}_${bounds.east}.${_extensions[dataSet.index]}',
    );
    try {
      // A file downloaded earlier is used again.
      if (!file.existsSync()) {
        if (_cancelled) {
          throw const GLMapException(
            GLMapErrorKind.cancelled,
            'The download was cancelled',
          );
        }
        final partial = File(
          '${directory.path}/${DateTime.now().microsecondsSinceEpoch}-${dataSet.name}.part',
        );
        final download = GLMapManager.downloadDataSet(
          dataSet,
          partial.path,
          bbox,
        );
        _downloads.add(download);
        final listening = download.progress.listen(
          (event) => _progress.add(
            AreaProgress(dataSet, event.downloaded, event.total),
          ),
        );
        try {
          await download.result;
          // Another download of the same bounds may have finished first.
          if (!file.existsSync()) partial.renameSync(file.path);
        } finally {
          await listening.cancel();
          if (partial.existsSync()) partial.deleteSync();
        }
      }
      _register(dataSet, file, bbox);
      final size = file.lengthSync();
      _progress.add(AreaProgress(dataSet, size, size, finished: true));
    } catch (error) {
      _progress.add(
        AreaProgress(dataSet, 0, 0, finished: true, error: '$error'),
      );
      rethrow;
    }
  }
}
