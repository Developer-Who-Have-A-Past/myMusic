import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../core/store.dart';
import '../main.dart';
import '../widgets/art.dart';
import 'dialogs.dart';

Future<String?> createPlaylist(BuildContext context) async {
  final name = (await askText(context, 'New playlist'))?.trim();
  if (name == null || name.isEmpty) return null;
  store.playlists.putIfAbsent(name, () => []);
  store.save();
  catalog.refresh();
  return name;
}

class AddToScreen extends StatelessWidget {
  const AddToScreen(this.path, {super.key});
  final String path;

  @override
  Widget build(BuildContext context) {
    void done(String where) {
      say(context, 'Added to $where');
      Navigator.pop(context);
    }

    void toPlaylist(String name) {
      final list = store.playlists[name]!;
      if (!list.contains(path)) list.add(path);
      store.save();
      catalog.refresh();
      done(name);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Add to')),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('Create playlist'),
          onTap: () async {
            final name = await createPlaylist(context);
            if (name != null && context.mounted) toPlaylist(name);
          },
        ),
        ListTile(
          leading: const Icon(Icons.queue_music),
          title: const Text('Queue'),
          onTap: () async {
            if (handler.currentPath == null) {
              await handler.playList([path], 0);
            } else {
              await handler.enqueue(path);
            }
            if (context.mounted) done('queue');
          },
        ),
        ListTile(
          leading: const Icon(Icons.favorite_border),
          title: const Text('Favourite tracks'),
          onTap: () {
            if (!store.favourites.contains(path)) {
              catalog.toggleFavourite(path);
            }
            done('favourites');
          },
        ),
        for (final name in store.playlists.keys)
          ListTile(
            leading: Art(catalog.playlist(name).firstOrNull, size: 40),
            title: Text(name),
            onTap: () => toPlaylist(name),
          ),
      ]),
    );
  }
}
