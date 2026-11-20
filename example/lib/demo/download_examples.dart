import 'dart:async';

import 'package:flutter/material.dart';
import 'package:glmap/glmap.dart';

import 'area_downloads.dart';
import 'common.dart';

class DownloadMapsDemo extends StatefulWidget {
  const DownloadMapsDemo({
    super.key,
    this.parent,
    this.title = 'Download Maps',
  });

  /// The id of the collection whose maps are listed; the top of the list without it.
  final int? parent;
  final String title;
  @override
  State<DownloadMapsDemo> createState() => _DownloadMapsDemoState();
}

class _DownloadMapsDemoState extends State<DownloadMapsDemo> {
  GLMapLocaleSettings? locale;
  List<(GLMapInfo, String)> maps = [];
  final subscriptions = <StreamSubscription<Object>>[];
  String query = '', status = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    try {
      locale = GLMapLocaleSettings(['en', 'native']);
      void changed(GLNativeObject object) {
        object.dispose();
        if (mounted) setState(() {});
      }

      subscriptions
        ..add(GLMapManager.stateChanged.listen(changed))
        ..add(GLMapManager.downloadProgress.listen(changed))
        ..add(
          GLMapManager.downloadFinished.listen((task) {
            final error = task.error;
            if (error != null && !error.isCancelled) status = error.message;
            changed(task);
          }),
        );
      load();
      if (widget.parent == null) update();
    } catch (error) {
      status = describeError(error);
    }
  }

  /// Reads the list stored on the device.
  void load() {
    final parent = widget.parent == null
        ? null
        : GLMapManager.mapWithID(widget.parent!);
    final loaded = [
      for (final map in parent?.subMaps ?? GLMapManager.maps)
        (map, map.localizedName(locale!) ?? 'Map ${map.mapID}'),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    parent?.dispose();
    for (final (map, _) in maps) {
      map.dispose();
    }
    maps = loaded;
    if (mounted) setState(() {});
  }

  /// Asks the server for a newer list.
  Future<void> update() async {
    setState(() {
      busy = true;
      status = '';
    });
    try {
      await GLMapManager.updateMapList();
      if (mounted) load();
    } catch (error) {
      if (mounted) setState(() => status = describeError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void act(void Function() action) {
    try {
      action();
    } catch (error) {
      status = describeError(error);
    }
    if (mounted) setState(() {});
  }

  void download(GLMapInfo map) {
    final tasks = GLMapManager.downloadDataSets(map, GLMapInfoDataSet.all);
    for (final task in tasks) {
      task.dispose();
    }
  }

  void cancel(GLMapInfo map) {
    final tasks = GLMapManager.downloadTasks(map.mapID, GLMapInfoDataSet.all);
    for (final task in tasks) {
      task
        ..cancel()
        ..dispose();
    }
  }

  @override
  void dispose() {
    for (final subscription in subscriptions) {
      subscription.cancel();
    }
    for (final (map, _) in maps) {
      map.dispose();
    }
    locale?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = maps
        .where((m) => m.$2.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Refresh catalog',
            onPressed: busy ? null : update,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search regions',
              ),
              onChanged: (v) => setState(() => query = v),
            ),
          ),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          if (status.isNotEmpty)
            Padding(padding: const EdgeInsets.all(12), child: Text(status)),
          Expanded(
            child: ListView.builder(
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final (map, name) = visible[index];
                final collection = map.isCollection;
                final onDevice = map.hasState(
                  GLMapInfoState.downloaded,
                  GLMapInfoDataSet.all,
                );
                final tasks = GLMapManager.downloadTasks(
                  map.mapID,
                  GLMapInfoDataSet.all,
                );
                var downloaded = 0, total = 0;
                for (final task in tasks) {
                  downloaded += task.downloaded;
                  total += task.total;
                  task.dispose();
                }
                final active =
                    tasks.isNotEmpty ||
                    map.hasState(
                      GLMapInfoState.inProgress,
                      GLMapInfoDataSet.all,
                    );
                void toggle() =>
                    act(() => active ? cancel(map) : download(map));
                return ListTile(
                  leading: Icon(
                    collection
                        ? Icons.folder_outlined
                        : onDevice
                        ? Icons.offline_pin_outlined
                        : Icons.map_outlined,
                  ),
                  title: Text(name),
                  subtitle: Text(
                    active
                        ? 'Downloading ${total > 0 ? (100 * downloaded / total).toStringAsFixed(0) : '…'}%'
                        : collection
                        ? 'Browse regions'
                        : onDevice
                        ? 'On device · ${(map.sizeOnDisk(GLMapInfoDataSet.all) / 1e6).toStringAsFixed(1)} MB'
                        : '${(map.sizeOnServer(GLMapInfoDataSet.all) / 1e6).toStringAsFixed(1)} MB',
                  ),
                  onTap: collection
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DownloadMapsDemo(
                              parent: map.mapID,
                              title: name,
                            ),
                          ),
                        )
                      : toggle,
                  trailing: collection
                      ? const Icon(Icons.chevron_right)
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: active
                                  ? 'Cancel download'
                                  : 'Download datasets',
                              onPressed: toggle,
                              icon: Icon(active ? Icons.close : Icons.download),
                            ),
                            if (onDevice)
                              IconButton(
                                tooltip: 'Delete downloaded data',
                                onPressed: () async {
                                  final yes = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text('Delete $name?'),
                                      content: const Text(
                                        'Remove downloaded datasets from this demo.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (yes == true) {
                                    act(
                                      () => GLMapManager.deleteDataSets(
                                        map,
                                        GLMapInfoDataSet.all,
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.delete_outline),
                              ),
                          ],
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DownloadBBoxDemo extends StatefulWidget {
  const DownloadBBoxDemo({super.key});
  @override
  State<DownloadBBoxDemo> createState() => _DownloadBBoxDemoState();
}

class _DownloadBBoxDemoState extends MapDemoState<DownloadBBoxDemo> {
  AreaDownload? request;
  StreamSubscription<AreaProgress>? subscription;
  @override
  String get title => 'Download BBox';
  @override
  String get api => 'GLMapManager · map + navigation + elevation for an area';
  @override
  Future<void> ready(GLMapController controller) async =>
      fit(bboxOf(townBounds));

  Future<void> download() async {
    await subscription?.cancel();
    final current = request = AreaDownload(townBounds);
    subscription = current.progress.listen(
      (event) => message(
        '${event.dataSet.name}: ${event.total > 0 ? (100 * event.downloaded / event.total).toStringAsFixed(0) : '…'}%${event.error == null ? '' : ' · ${event.error}'}',
      ),
    );
    message('Downloading three datasets…');
    await current.result;
    GLMapManager.tileDownloadingAllowed = false;
    map!.reloadTiles();
    message('Area downloaded and registered with the SDK');
  }

  @override
  Widget controls() => Wrap(
    spacing: 8,
    children: [
      button('Download this area', download),
      OutlinedButton(
        onPressed: request == null ? null : () => request!.cancel(),
        child: const Text('Cancel'),
      ),
    ],
  );
  @override
  void dispose() {
    subscription?.cancel();
    request?.cancel();
    super.dispose();
  }
}
