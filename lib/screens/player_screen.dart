import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/store.dart';
import '../main.dart';
import '../widgets/art.dart';
import 'add_to_screen.dart';
import 'queue_screen.dart';
import 'sheets.dart';
import 'track_menu.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  String _time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([handler.ticks, catalog]),
        builder: (context, _) {
          final path = handler.currentPath;
          if (path == null) {
            return Scaffold(
                appBar: AppBar(),
                body: const Center(child: Text('Nothing is playing')));
          }
          final state = handler.player.state;
          final max = state.duration.inMilliseconds.toDouble();
          final pos =
              state.position.inMilliseconds.toDouble().clamp(0.0, max);
          final size = MediaQuery.of(context).size;
          final fav = store.favourites.contains(path);
          void go(Widget page) => Navigator.push(
              context, MaterialPageRoute(builder: (_) => page));
          Widget white(IconData icon, VoidCallback onPressed,
                  {double size = 28, bool on = false, String? tip}) =>
              IconButton(
                  tooltip: tip,
                  iconSize: size,
                  color: on ? navy : Colors.white,
                  icon: Icon(icon),
                  onPressed: onPressed);

          return Scaffold(
            body: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomRight,
                  colors: [paper, paper, amber, plum],
                  stops: [0, .35, .72, 1],
                ),
              ),
              child: SafeArea(
                child: Column(children: [
                  Row(children: [
                    IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down),
                        onPressed: () => Navigator.pop(context)),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        const rates = [1.0, 1.25, 1.5, 0.75];
                        final next = (rates.indexOf(state.rate) + 1) % 4;
                        handler.player.setRate(rates[next]);
                        handler.ticks.value++;
                      },
                      child: Text('${state.rate}x'),
                    ),
                    IconButton(
                        tooltip: 'Volume',
                        icon: const Icon(Icons.volume_up_outlined),
                        onPressed: () => showVolume(context)),
                    IconButton(
                        tooltip: 'Equalizer',
                        icon: const Icon(Icons.equalizer),
                        onPressed: () => showEqualizer(context)),
                    IconButton(
                        tooltip: 'More',
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => showTrackMenu(context, path)),
                  ]),
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                              maxWidth: size.width * .7, maxHeight: 340),
                          child: AspectRatio(
                              aspectRatio: 1, child: Art(path, radius: 24)),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(children: [
                      Text(store.title(path),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(store.artist(path),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  const SizedBox(height: 32),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        white(Icons.queue_music,
                            () => go(const QueueScreen()), tip: 'Queue'),
                        white(fav ? Icons.favorite : Icons.favorite_border,
                            () => catalog.toggleFavourite(path),
                            tip: 'Favourite'),
                        white(Icons.add, () => go(AddToScreen(path)),
                            tip: 'Add to'),
                      ]),
                  Slider(
                    activeColor: Colors.white,
                    thumbColor: Colors.white,
                    value: pos,
                    max: max > 0 ? max : 1,
                    onChanged: (v) =>
                        handler.seek(Duration(milliseconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_time(state.position),
                              style: const TextStyle(color: Colors.white)),
                          Text(_time(state.duration),
                              style: const TextStyle(color: Colors.white)),
                        ]),
                  ),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        white(Icons.shuffle, handler.toggleShuffle,
                            on: handler.shuffle, tip: 'Shuffle'),
                        white(Icons.skip_previous, handler.skipToPrevious,
                            size: 36),
                        white(state.playing ? Icons.pause : Icons.play_arrow,
                            handler.player.playOrPause,
                            size: 52),
                        white(Icons.skip_next, handler.skipToNext, size: 36),
                        white(
                            handler.mode == PlaylistMode.single
                                ? Icons.repeat_one
                                : Icons.repeat,
                            handler.nextRepeatMode,
                            on: handler.mode != PlaylistMode.none,
                            tip: 'Repeat'),
                      ]),
                  const SizedBox(height: 24),
                ]),
              ),
            ),
          );
        },
      );
}
