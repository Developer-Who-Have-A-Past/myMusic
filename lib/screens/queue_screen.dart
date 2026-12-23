import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/store.dart';
import '../main.dart';
import '../widgets/art.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: handler.ticks,
        builder: (context, _, __) {
          final list = handler.player.state.playlist;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Queue'),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text(list.medias.isEmpty
                      ? '0/0'
                      : '${list.index + 1}/${list.medias.length}'),
                ),
              ],
            ),
            body: ListView.builder(
              itemExtent: 72,
              itemCount: list.medias.length,
              itemBuilder: (_, i) {
                final path = list.medias[i].extras?['path'] as String? ?? '';
                return ListTile(
                  selected: i == list.index,
                  selectedColor: amber,
                  leading: Art(path, size: 48),
                  title: Text(store.title(path),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(store.artist(path),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: i == list.index
                      ? const Icon(Icons.equalizer)
                      : IconButton(
                          tooltip: 'Remove from queue',
                          icon: const Icon(Icons.close),
                          onPressed: () => handler.player.remove(i)),
                  onTap: () => handler.player.jump(i),
                );
              },
            ),
          );
        },
      );
}
