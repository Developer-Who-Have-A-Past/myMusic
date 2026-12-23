import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'audio_ops.dart';

bool isAudio(String path) {
  final e = p.extension(path).toLowerCase();
  return e.isNotEmpty && audioExtensions.contains(e.substring(1));
}

Future<bool> requestAccess() async {
  if (!Platform.isAndroid) return true;
  // Android 13+ uses `audio`, older versions use `storage`.
  final r = await [Permission.audio, Permission.storage].request();
  return r.values.any((s) => s.isGranted);
}

Future<List<String>> defaultRoots() async {
  if (Platform.isAndroid) return ['/storage/emulated/0'];
  final home = Platform.environment['USERPROFILE'] ?? '.';
  return [p.join(home, 'Music'), p.join(home, 'Downloads')];
}

/// Walks folders one at a time so one unreadable folder does not stop the scan.
Future<List<String>> scan(List<String> roots) async {
  final found = <String>{};
  final queue = <Directory>[for (final r in roots) Directory(r)];
  while (queue.isNotEmpty) {
    final dir = queue.removeLast();
    try {
      await for (final e in dir.list(followLinks: false)) {
        final name = p.basename(e.path);
        if (e is Directory) {
          if (!name.startsWith('.') && name != 'Android') queue.add(e);
        } else if (e is File && isAudio(e.path)) {
          found.add(e.path);
        }
      }
    } on FileSystemException {
      // No permission for this folder.
    }
  }
  return found.toList()
    ..sort((a, b) =>
        p.basename(a).toLowerCase().compareTo(p.basename(b).toLowerCase()));
}

Future<Directory> editsDir() async {
  final Directory dir;
  if (Platform.isAndroid) {
    dir = Directory('/storage/emulated/0/Music/myMusic');
  } else {
    final home = Platform.environment['USERPROFILE'];
    final base =
        home ?? (await getApplicationDocumentsDirectory()).path;
    dir = Directory(p.join(base, 'Music', 'myMusic'));
  }
  return dir.create(recursive: true);
}
