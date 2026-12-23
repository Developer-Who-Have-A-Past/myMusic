import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/catalog.dart';
import '../core/store.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_list.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: TextField(
            autofocus: true,
            decoration: const InputDecoration(
                hintText: 'Song, artist or album', border: InputBorder.none),
            onChanged: (v) => setState(() => query = v.toLowerCase()),
          ),
        ),
        bottomNavigationBar: const MiniPlayer(),
        body: ListenableBuilder(
          listenable: catalog,
          builder: (_, __) => TrackList(
            songs: catalog.songs
                .where((s) => '${store.title(s)} ${store.artist(s)} '
                        '${store.album(s)} ${p.basename(s)}'
                    .toLowerCase()
                    .contains(query))
                .toList(),
          ),
        ),
      );
}
