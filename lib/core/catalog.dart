import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'library.dart';
import 'store.dart';

final catalog = Catalog();

/// All songs on the device. Screens redraw when it changes.
class Catalog extends ChangeNotifier {
  List<String> songs = [];
  final Map<String, DateTime> dates = {};
  bool loading = false;

  void refresh() => notifyListeners();

  /// Returns false if audio access was refused.
  Future<bool> scanDevice() async {
    loading = true;
    notifyListeners();
    final allowed = await requestAccess();
    if (allowed) {
      final found = await scan([...await defaultRoots(), ...store.folders]);
      songs = [];
      add([...found, ...store.files.where((f) => File(f).existsSync())]);
    }
    loading = false;
    notifyListeners();
    return allowed;
  }

  void add(List<String> found) {
    for (final s in found) {
      try {
        dates[s] = File(s).lastModifiedSync();
      } on FileSystemException {
        dates[s] = DateTime(1970);
      }
    }
    songs = {...songs, ...found}.toList();
    notifyListeners();
    _readTags(found);
  }

  Future<void> _readTags(List<String> list) async {
    var done = 0;
    for (final s in list) {
      if (store.tags.containsKey(s)) continue;
      await store.readTags(s);
      if (++done % 25 == 0) notifyListeners();
    }
    if (done > 0) {
      await store.save();
      notifyListeners();
    }
  }

  Future<void> addFolder() async {
    final dir = await FilePicker.platform.getDirectoryPath();
    if (dir == null) return;
    store.folders.add(dir);
    store.save();
    add(await scan([dir]));
  }

  Future<void> addFiles() async {
    final r = await FilePicker.platform
        .pickFiles(allowMultiple: true, type: FileType.any);
    final picked = r?.paths.whereType<String>().where(isAudio).toList() ?? [];
    store.files.addAll(picked);
    store.save();
    add(picked);
  }

  void forget(String old, [String? renamed]) {
    store.replace(old, renamed);
    songs = songs.where((s) => s != old).toList();
    notifyListeners();
    if (renamed != null) add([renamed]);
  }

  bool toggleFavourite(String path) {
    final added = !store.favourites.remove(path);
    if (added) store.favourites.add(path);
    store.save();
    notifyListeners();
    return added;
  }

  List<String> get favourites =>
      songs.where(store.favourites.contains).toList();

  List<String> get recentlyAdded {
    final list = [...songs]..sort((a, b) =>
        (dates[b] ?? DateTime(1970)).compareTo(dates[a] ?? DateTime(1970)));
    return list;
  }

  List<String> get recentlyPlayed =>
      store.recent.where(songs.contains).toList();

  List<String> get mostPlayed {
    final list = songs.where(store.plays.containsKey).toList()
      ..sort((a, b) => store.plays[b]!.compareTo(store.plays[a]!));
    return list.take(100).toList();
  }

  List<String> playlist(String name) =>
      (store.playlists[name] ?? []).where((s) => File(s).existsSync()).toList();

  List<String> sorted(List<String> list, String by) {
    int byTitle(String a, String b) =>
        store.title(a).toLowerCase().compareTo(store.title(b).toLowerCase());
    if (by == 'date') {
      return [...list]..sort((a, b) =>
          (dates[b] ?? DateTime(1970)).compareTo(dates[a] ?? DateTime(1970)));
    }
    if (by == 'artist') {
      return [...list]..sort((a, b) {
          final r = store
              .artist(a)
              .toLowerCase()
              .compareTo(store.artist(b).toLowerCase());
          return r != 0 ? r : byTitle(a, b);
        });
    }
    return [...list]..sort(byTitle);
  }

  /// Songs grouped by album, artist or folder, with groups in name order.
  Map<String, List<String>> groups(String Function(String) key) {
    final map = <String, List<String>>{};
    for (final s in songs) {
      map.putIfAbsent(key(s), () => []).add(s);
    }
    final keys = map.keys.toList()
      ..sort((a, b) => p
          .basename(a)
          .toLowerCase()
          .compareTo(p.basename(b).toLowerCase()));
    return {for (final k in keys) k: sorted(map[k]!, 'name')};
  }
}
