import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/catalog.dart';
import '../core/store.dart';
import '../widgets/art.dart';
import '../widgets/az_list.dart';
import '../widgets/track_list.dart';
import 'collection_screen.dart';
import 'dialogs.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

String _tracks(int n) => n == 1 ? '1 track' : '$n tracks';

class FavouritesTab extends StatelessWidget {
  const FavouritesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final list = catalog.sorted(catalog.favourites, 'name');
    if (list.isEmpty) {
      return const Center(child: Text('Tap the heart on a song to add it here'));
    }
    return Column(children: [
      ListHeader(songs: list),
      Expanded(child: TrackList(songs: list)),
    ]);
  }
}

class TracksTab extends StatelessWidget {
  const TracksTab({super.key});

  @override
  Widget build(BuildContext context) {
    final list = catalog.sorted(catalog.songs, store.sort);
    const names = {'name': 'Name', 'date': 'Date added', 'artist': 'Artist'};
    return Column(children: [
      ListHeader(
        songs: list,
        sort: PopupMenuButton<String>(
          onSelected: (v) {
            store.sort = v;
            store.save();
            catalog.refresh();
          },
          itemBuilder: (_) => [
            for (final n in names.entries)
              PopupMenuItem(value: n.key, child: Text(n.value)),
          ],
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.sort),
            const SizedBox(width: 8),
            Text(names[store.sort] ?? 'Name'),
          ]),
        ),
      ),
      Expanded(
          child: TrackList(songs: list, letters: store.sort == 'name')),
    ]);
  }
}

class PlaylistsTab extends StatelessWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final smart = <String, List<String> Function()>{
      'Recently added': () => catalog.recentlyAdded.take(100).toList(),
      'Most played': () => catalog.mostPlayed,
      'Recently played': () => catalog.recentlyPlayed,
      'Favourite tracks': () => catalog.favourites,
    };
    final names = store.playlists.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return ListView(children: [
      SizedBox(
        height: 180,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(8),
          children: [
            for (final s in smart.entries)
              GestureDetector(
                onTap: () =>
                    _open(context, CollectionScreen(s.key, s.value)),
                child: Container(
                  width: 120,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(children: [
                    Art(s.value().firstOrNull, size: 120, radius: 20),
                    Text(s.key, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(_tracks(s.value().length),
                        style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
              ),
          ],
        ),
      ),
      for (final name in names)
        ListTile(
          leading: Art(catalog.playlist(name).firstOrNull, size: 48),
          title: Text(name),
          trailing: Text(_tracks(catalog.playlist(name).length)),
          onTap: () => _open(
              context,
              CollectionScreen(name, () => catalog.playlist(name),
                  playlist: name)),
          onLongPress: () async {
            if (await confirm(context, 'Delete playlist?',
                '$name will be deleted. Your songs stay.')) {
              store.playlists.remove(name);
              store.save();
              catalog.refresh();
            }
          },
        ),
    ]);
  }
}

class AlbumsTab extends StatelessWidget {
  const AlbumsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = catalog.groups(store.album);
    final names = groups.keys.toList();
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          childAspectRatio: .78,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8),
      itemCount: names.length,
      itemBuilder: (_, i) {
        final songs = groups[names[i]]!;
        return GestureDetector(
          onTap: () => _open(
              context,
              CollectionScreen(
                  names[i],
                  () => catalog.songs
                      .where((s) => store.album(s) == names[i])
                      .toList())),
          child: Column(children: [
            Expanded(
                child: AspectRatio(
                    aspectRatio: 1, child: Art(songs.first, radius: 20))),
            Text(names[i], maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('${store.artist(songs.first)} | ${_tracks(songs.length)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall),
          ]),
        );
      },
    );
  }
}

class ArtistsTab extends StatelessWidget {
  const ArtistsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = catalog.groups(store.artist);
    final names = groups.keys.toList();
    return AzList(
      count: names.length,
      label: (i) => names[i],
      itemBuilder: (_, i) {
        final songs = groups[names[i]]!;
        final albums = songs.map(store.album).toSet().length;
        return ListTile(
          leading: Art(songs.first, size: 48),
          title: Text(names[i], maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('$albums album${albums == 1 ? '' : 's'} | '
              '${_tracks(songs.length)}'),
          onTap: () => _open(
              context,
              CollectionScreen(
                  names[i],
                  () => catalog.songs
                      .where((s) => store.artist(s) == names[i])
                      .toList())),
        );
      },
    );
  }
}

class FoldersTab extends StatelessWidget {
  const FoldersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = catalog.groups(p.dirname);
    final paths = groups.keys.toList();
    return AzList(
      count: paths.length,
      label: (i) => p.basename(paths[i]),
      itemBuilder: (_, i) {
        final dir = paths[i];
        return ListTile(
          leading: const Icon(Icons.folder, size: 40),
          title: Text(p.basename(dir),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
              dir.replaceFirst('/storage/emulated/0', '/Internal storage'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          trailing: Text('${groups[dir]!.length}'),
          onTap: () => _open(
              context,
              CollectionScreen(
                  p.basename(dir),
                  () => catalog.songs
                      .where((s) => p.dirname(s) == dir)
                      .toList())),
        );
      },
    );
  }
}
