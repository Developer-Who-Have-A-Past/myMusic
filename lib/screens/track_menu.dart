import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/library.dart';
import '../core/native.dart';
import '../core/store.dart';
import '../main.dart';
import 'add_to_screen.dart';
import 'collection_screen.dart';
import 'dialogs.dart';
import 'editor.dart';

/// Every action available for one song.
Future<void> showTrackMenu(BuildContext context, String path,
    {String? playlist}) async {
  final fav = store.favourites.contains(path);
  final actions = <String, String>{
    'fav': fav ? 'Remove from favourites' : 'Add to favourites',
    'add': 'Add to',
    if (playlist != null) 'remove': 'Remove from playlist',
    'edit': 'Edit audio',
    'share': 'Share',
    'details': 'Track details',
    'album': 'Album',
    'artist': 'Artist',
    if (Platform.isAndroid) 'ringtone': 'Set as ringtone',
    'rename': 'Rename file',
    'delete': 'Delete',
  };
  final action = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
        child: ListView(shrinkWrap: true, children: [
          for (final a in actions.entries)
            ListTile(
                dense: true,
                title: Text(a.value),
                onTap: () => Navigator.pop(c, a.key)),
        ]),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  void go(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  switch (action) {
    case 'fav':
      catalog.toggleFavourite(path);
    case 'add':
      go(AddToScreen(path));
    case 'remove':
      store.playlists[playlist]?.remove(path);
      store.save();
      catalog.refresh();
    case 'edit':
      await openEditor(context, path);
    case 'share':
      try {
        await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
      } catch (e) {
        if (context.mounted) say(context, 'Could not share: $e');
      }
    case 'details':
      await _details(context, path);
    case 'album':
      final name = store.album(path);
      go(CollectionScreen(name,
          () => catalog.songs.where((s) => store.album(s) == name).toList()));
    case 'artist':
      final name = store.artist(path);
      go(CollectionScreen(name,
          () => catalog.songs.where((s) => store.artist(s) == name).toList()));
    case 'ringtone':
      await _ringtone(context, path);
    case 'rename':
      await _rename(context, path);
    case 'delete':
      if (await confirm(context, 'Delete file?',
          '${p.basename(path)} will be removed permanently.')) {
        await handler.player.stop();
        if (context.mounted &&
            await _change(context, () => File(path).delete())) {
          catalog.forget(path);
        }
      }
  }
}

Future<void> openEditor(BuildContext context, String path) async {
  await handler.pause();
  if (!context.mounted) return;
  await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) =>
              Theme(data: editorTheme, child: EditorPage(path: path))));
  await catalog.scanDevice();
}

Future<void> _details(BuildContext context, String path) async {
  var size = 'Unknown';
  try {
    size = '${(await File(path).length() / 1048576).toStringAsFixed(1)} MB';
  } on FileSystemException {
    // Keep "Unknown".
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Track details'),
      content: SelectableText('Title: ${store.title(path)}\n'
          'Artist: ${store.artist(path)}\n'
          'Album: ${store.album(path)}\n'
          'Format: ${p.extension(path).replaceFirst('.', '').toUpperCase()}\n'
          'Size: $size\n'
          'Times played: ${store.plays[path] ?? 0}\n'
          'Location: $path'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Close')),
      ],
    ),
  );
}

Future<void> _ringtone(BuildContext context, String path) async {
  try {
    final out = p.join((await editsDir()).path,
        '${p.basenameWithoutExtension(path)}_ringtone.mp3');
    final session = await FFmpegKit.executeWithArguments([
      '-y', '-i', path, '-map', '0:a:0', '-c:a', 'libmp3lame', '-q:a', '2', out,
    ]);
    if (!ReturnCode.isSuccess(await session.getReturnCode())) {
      throw Exception('conversion failed');
    }
    final result = await nativeChannel
        .invokeMethod<String>('setRingtone', {'path': out});
    if (!context.mounted) return;
    say(
        context,
        result == 'permission'
            ? 'Allow "Modify system settings", then try again.'
            : 'Ringtone set.');
  } catch (e) {
    if (context.mounted) say(context, 'Could not set ringtone: $e');
  }
}

/// Retries once after asking for "All files access" on Android.
Future<bool> _change(
    BuildContext context, Future<void> Function() change) async {
  try {
    await change();
    return true;
  } on FileSystemException {
    if (Platform.isAndroid &&
        (await Permission.manageExternalStorage.request()).isGranted) {
      try {
        await change();
        return true;
      } on FileSystemException {
        // Reported below.
      }
    }
    if (context.mounted) say(context, 'The file could not be changed.');
    return false;
  }
}

Future<void> _rename(BuildContext context, String path) async {
  final name = (await askText(
          context, 'Rename file', p.basenameWithoutExtension(path)))
      ?.trim();
  if (name == null || name.isEmpty || !context.mounted) return;
  if (name.contains('/') || name.contains(r'\')) {
    return say(context, 'A name cannot contain slashes.');
  }
  final target = p.join(p.dirname(path), '$name${p.extension(path)}');
  if (File(target).existsSync()) {
    return say(context, 'That name is already used.');
  }
  await handler.player.stop(); // Windows cannot rename a playing file.
  if (context.mounted &&
      await _change(context, () => File(path).rename(target))) {
    catalog.forget(path, target);
  }
}
