import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/store.dart';
import '../main.dart';
import '../screens/player_screen.dart';
import '../screens/queue_screen.dart';
import 'art.dart';

/// Floating bar at the bottom. Tap or swipe up for the full player.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: handler.ticks,
        builder: (context, _, __) {
          final path = handler.currentPath;
          if (path == null) return const SizedBox.shrink();
          void open() => Navigator.push(
              context,
              MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => const PlayerScreen()));
          Widget button(IconData icon, VoidCallback onPressed) => IconButton(
              color: Colors.white,
              visualDensity: VisualDensity.compact,
              icon: Icon(icon),
              onPressed: onPressed);
          return SafeArea(
            top: false,
            child: GestureDetector(
              onTap: open,
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) < 0) open();
              },
              child: Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                decoration: BoxDecoration(
                    color: navy, borderRadius: BorderRadius.circular(32)),
                child: Row(children: [
                  Art(path, size: 44, radius: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(store.title(path),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white)),
                          Text(store.artist(path),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                        ]),
                  ),
                  button(Icons.skip_previous, handler.skipToPrevious),
                  button(
                      handler.player.state.playing
                          ? Icons.pause
                          : Icons.play_arrow,
                      handler.player.playOrPause),
                  button(Icons.skip_next, handler.skipToNext),
                  button(
                      Icons.queue_music,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const QueueScreen()))),
                ]),
              ),
            ),
          );
        },
      );
}
