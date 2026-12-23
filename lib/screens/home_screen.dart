import 'dart:io';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/native.dart';
import '../core/updater.dart';
import '../main.dart';
import '../widgets/mini_player.dart';
import 'add_to_screen.dart';
import 'dialogs.dart';
import 'recorder.dart';
import 'search_screen.dart';
import 'sheets.dart';
import 'tabs.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.openWith});

  /// A file passed by Windows "Open with".
  final String? openWith;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    var opened = widget.openWith;
    if (Platform.isAndroid) {
      nativeChannel.setMethodCallHandler((call) async {
        if (call.method == 'opened') await _openFile(call.arguments as String);
      });
      opened = await nativeChannel.invokeMethod<String>('takeOpened');
    }
    if (opened != null) await _openFile(opened);
    await _scan();
    await handler.restore();
    if (mounted) await checkForUpdate(context);
  }

  Future<void> _scan() async {
    if (!await catalog.scanDevice() && mounted) {
      say(context, 'Allow audio access to list your music.');
    }
  }

  Future<void> _openFile(String path) async {
    if (!File(path).existsSync()) return;
    catalog.add([path]);
    await handler.playList([path], 0);
  }

  Future<void> _tool(String action) async {
    switch (action) {
      case 'folder':
        await catalog.addFolder();
      case 'files':
        await catalog.addFiles();
      case 'rescan':
        await _scan();
      case 'record':
        await handler.pause();
        if (!mounted) return;
        final path = await recordVoice(context);
        if (path != null) catalog.add([path]);
      case 'sleep':
        await showSleepTimer(context);
      case 'eq':
        await showEqualizer(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = [
      'Favourites', 'Playlists', 'Tracks', 'Albums', 'Artists', 'Folders'
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          title: Row(children: [
            Image.asset('assets/logo.png', width: 36, height: 36),
            const SizedBox(width: 10),
            const Flexible(
              child: Text('myMusic',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ]),
          actions: [
            IconButton(
                tooltip: 'New playlist',
                icon: const Icon(Icons.add),
                onPressed: () => createPlaylist(context)),
            IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.search),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SearchScreen()))),
            PopupMenuButton<String>(
              onSelected: _tool,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'folder', child: Text('Add folder')),
                PopupMenuItem(value: 'files', child: Text('Add files')),
                PopupMenuItem(value: 'rescan', child: Text('Rescan')),
                PopupMenuItem(value: 'record', child: Text('Record voice')),
                PopupMenuItem(value: 'sleep', child: Text('Sleep timer')),
                PopupMenuItem(value: 'eq', child: Text('Equalizer')),
              ],
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicator: const BoxDecoration(),
            labelColor: navy,
            unselectedLabelColor: Colors.black38,
            labelStyle:
                const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontSize: 15),
            tabs: [for (final t in tabs) Tab(text: t)],
          ),
        ),
        bottomNavigationBar: const MiniPlayer(),
        body: Material(
          color: paper,
          clipBehavior: Clip.antiAlias,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(28)),
          child: ListenableBuilder(
            listenable: catalog,
            builder: (_, __) => Column(children: [
              if (catalog.loading) const LinearProgressIndicator(),
              const Expanded(child: _Pages()),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Pages extends StatelessWidget {
  const _Pages();

  @override
  Widget build(BuildContext context) => TabBarView(children: [
        for (final page in <Widget Function()>[
          FavouritesTab.new,
          PlaylistsTab.new,
          TracksTab.new,
          AlbumsTab.new,
          ArtistsTab.new,
          FoldersTab.new,
        ])
          ListenableBuilder(listenable: catalog, builder: (_, __) => page()),
      ]);
}
