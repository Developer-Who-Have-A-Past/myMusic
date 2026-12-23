import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

late final Store store;

/// Everything that must survive closing the app, kept in one JSON file.
class Store {
  Store._(this._file, this._artDir);
  final File _file;
  final Directory _artDir;

  Set<String> folders = {}, files = {}, favourites = {};
  Map<String, List<String>> playlists = {};
  Map<String, Map<String, String>> tags = {};
  List<String> queue = [];
  List<String> recent = [];
  Map<String, int> plays = {};
  int index = 0, positionMs = 0;
  String sort = 'name';
  List<double> eq = [0, 0, 0]; // bass, mid, treble

  Future<void> _writing = Future.value();
  Future<void> _ffmpegQueue = Future.value();
  final Map<String, Future<String?>> _art = {};

  static Future<Store> load() async {
    final dir = await getApplicationSupportDirectory();
    final art = await Directory(p.join(dir.path, 'art')).create(recursive: true);
    final s = Store._(File(p.join(dir.path, 'library.json')), art);
    try {
      final j = jsonDecode(await s._file.readAsString()) as Map<String, dynamic>;
      s.folders = Set<String>.from(j['folders'] ?? []);
      s.files = Set<String>.from(j['files'] ?? []);
      s.favourites = Set<String>.from(j['favourites'] ?? []);
      s.playlists = (j['playlists'] as Map? ?? {}).map(
          (k, v) => MapEntry(k as String, List<String>.from(v as List)));
      s.tags = (j['tags'] as Map? ?? {}).map((k, v) =>
          MapEntry(k as String, Map<String, String>.from(v as Map)));
      s.queue = List<String>.from(j['queue'] ?? []);
      s.recent = List<String>.from(j['recent'] ?? []);
      s.plays = Map<String, int>.from(j['plays'] ?? {});
      s.index = j['index'] ?? 0;
      s.positionMs = j['positionMs'] ?? 0;
      s.sort = j['sort'] ?? 'name';
      s.eq = [for (final v in j['eq'] ?? [0, 0, 0]) (v as num).toDouble()];
    } catch (_) {
      // First run, or a damaged file: start empty.
    }
    return s;
  }

  /// Writes one after another so two saves never clash.
  Future<void> save() {
    final data = jsonEncode({
      'folders': folders.toList(),
      'files': files.toList(),
      'favourites': favourites.toList(),
      'playlists': playlists,
      'tags': tags,
      'queue': queue,
      'recent': recent,
      'plays': plays,
      'index': index,
      'positionMs': positionMs,
      'sort': sort,
      'eq': eq,
    });
    return _writing = _writing.then((_) async {
      try {
        final tmp = File('${_file.path}.tmp');
        await tmp.writeAsString(data, flush: true);
        await tmp.rename(_file.path);
      } on FileSystemException {
        // Keep the previous copy; the next save tries again.
      }
    });
  }

  /// Runs FFmpeg jobs one at a time so scrolling stays smooth.
  Future<T> _next<T>(Future<T> Function() job) {
    final result = _ffmpegQueue.then((_) => job());
    _ffmpegQueue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Map<String, String>> readTags(String path) async {
    final cached = tags[path];
    if (cached != null) return cached;
    return _next(() async {
      final found = <String, String>{};
      try {
        final info = (await FFprobeKit.getMediaInformation(path))
            .getMediaInformation();
        final maps = [
          for (final s in info?.getStreams() ?? []) s.getTags(),
          info?.getTags(),
        ];
        for (final m in maps) {
          m?.forEach((k, v) {
            final key = '$k'.toLowerCase();
            if (const {'title', 'artist', 'album'}.contains(key)) {
              // Some download sites leave web codes in their tags.
              found[key] = '$v'
                  .replaceAll('&#039;', "'")
                  .replaceAll('&quot;', '"')
                  .replaceAll('&amp;', '&');
            }
          });
        }
      } catch (_) {
        // Unreadable tags: the file name is shown instead.
      }
      return tags[path] = found;
    });
  }

  /// Path of a small cover image, or null if the file has none.
  Future<String?> art(String path) => _art[path] ??= _next(() async {
        // FNV hash gives a stable file name for each song.
        var h = 0x811c9dc5;
        for (final c in path.codeUnits) {
          h = ((h ^ c) * 0x01000193) & 0xffffffff;
        }
        final jpg = File(p.join(_artDir.path, '$h.jpg'));
        final none = File(p.join(_artDir.path, '$h.none'));
        if (await jpg.exists()) return jpg.path;
        if (await none.exists()) return null;
        final session = await FFmpegKit.executeWithArguments([
          '-y', '-i', path, '-map', '0:v:0', '-frames:v', '1',
          '-vf', 'scale=300:-2', jpg.path,
        ]);
        if (ReturnCode.isSuccess(await session.getReturnCode()) &&
            await jpg.exists()) {
          return jpg.path;
        }
        await none.create();
        return null;
      });

  /// Updates every list after a file is renamed or deleted.
  void replace(String old, [String? renamed]) {
    for (final set in [files, favourites]) {
      if (set.remove(old) && renamed != null) set.add(renamed);
    }
    List<String> swap(List<String> list) => [
          for (final s in list)
            if (s != old) s else if (renamed != null) renamed
        ];
    playlists = playlists.map((k, v) => MapEntry(k, swap(v)));
    queue = swap(queue);
    recent = swap(recent);
    final count = plays.remove(old);
    if (count != null && renamed != null) plays[renamed] = count;
    final t = tags.remove(old);
    if (t != null && renamed != null) tags[renamed] = t;
    save();
  }

  /// Feeds the "Recently played" and "Most played" lists.
  void played(String path) {
    recent = [path, ...recent.where((s) => s != path)].take(100).toList();
    plays[path] = (plays[path] ?? 0) + 1;
    save();
  }

  String title(String path) =>
      tags[path]?['title'] ?? p.basenameWithoutExtension(path);
  String artist(String path) => tags[path]?['artist'] ?? 'Unknown artist';
  String album(String path) => tags[path]?['album'] ?? 'Unknown album';
}
