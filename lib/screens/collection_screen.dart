import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_list.dart';

/// Songs of one album, artist, folder or playlist.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen(this.title, this.songs, {super.key, this.playlist});
  final String title;
  final List<String> Function() songs;
  final String? playlist;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        bottomNavigationBar: const MiniPlayer(),
        body: ListenableBuilder(
          listenable: catalog,
          builder: (_, __) {
            final list = songs();
            return Column(children: [
              ListHeader(songs: list),
              Expanded(child: TrackList(songs: list, playlist: playlist)),
            ]);
          },
        ),
      );
}
