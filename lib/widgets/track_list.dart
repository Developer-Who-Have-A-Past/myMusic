import 'package:flutter/material.dart';

import '../core/store.dart';
import '../main.dart';
import '../screens/track_menu.dart';
import 'art.dart';
import 'az_list.dart';

/// The sort label with shuffle and play buttons above a list.
class ListHeader extends StatelessWidget {
  const ListHeader({super.key, required this.songs, this.sort});
  final List<String> songs;
  final Widget? sort;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
        child: Row(children: [
          sort ?? Text('${songs.length} tracks'),
          const Spacer(),
          IconButton.filledTonal(
            tooltip: 'Shuffle',
            icon: const Icon(Icons.shuffle),
            onPressed: songs.isEmpty
                ? null
                : () {
                    final list = [...songs]..shuffle();
                    handler.playList(list, 0);
                  },
          ),
          IconButton.filledTonal(
            tooltip: 'Play',
            icon: const Icon(Icons.play_arrow),
            onPressed:
                songs.isEmpty ? null : () => handler.playList(songs, 0),
          ),
        ]),
      );
}

class TrackList extends StatelessWidget {
  const TrackList(
      {super.key, required this.songs, this.playlist, this.letters = false});
  final List<String> songs;

  /// Set when showing a user playlist, to allow removing songs.
  final String? playlist;
  final bool letters;

  @override
  Widget build(BuildContext context) => AzList(
        count: songs.length,
        label: letters ? (i) => store.title(songs[i]) : null,
        itemBuilder: (_, i) {
          final s = songs[i];
          return ListTile(
            leading: Art(s, size: 48),
            title: Text(store.title(s),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(store.artist(s),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => showTrackMenu(context, s, playlist: playlist),
            ),
            onTap: () => handler.playList(songs, i),
          );
        },
      );
}
