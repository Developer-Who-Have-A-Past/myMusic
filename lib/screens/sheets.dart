import 'package:flutter/material.dart';

import '../core/store.dart';
import '../main.dart';
import 'dialogs.dart';

Future<void> showSleepTimer(BuildContext context) async {
  final minutes = await showModalBottomSheet<int>(
    context: context,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        for (final m in [0, 15, 30, 45, 60])
          ListTile(
              title: Text(m == 0 ? 'Turn off' : '$m minutes'),
              onTap: () => Navigator.pop(c, m)),
      ]),
    ),
  );
  if (minutes == null || !context.mounted) return;
  handler.sleepAfter(minutes == 0 ? null : Duration(minutes: minutes));
  say(context,
      minutes == 0 ? 'Sleep timer off' : 'Pausing in $minutes minutes');
}

Future<void> showEqualizer(BuildContext context) async {
  const names = ['Bass', 'Mid', 'Treble'];
  await showModalBottomSheet<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (c, update) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            ListTile(
              leading: SizedBox(width: 50, child: Text(names[i])),
              title: Slider(
                min: -12,
                max: 12,
                value: store.eq[i],
                onChanged: (v) => update(() => store.eq[i] = v),
                onChangeEnd: (_) async {
                  if (!await handler.applyEqualizer() && c.mounted) {
                    say(context, 'Live equalizer is not supported here.');
                  }
                },
              ),
              trailing: Text('${store.eq[i].round()} dB'),
            ),
        ]),
      ),
    ),
  );
  store.save();
}

Future<void> showVolume(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (c, update) => SafeArea(
          child: ListTile(
            leading: const Icon(Icons.volume_up),
            title: Slider(
              max: 100,
              value: handler.player.state.volume.clamp(0.0, 100.0),
              onChanged: (v) async {
                await handler.player.setVolume(v);
                if (c.mounted) update(() {});
              },
            ),
          ),
        ),
      ),
    );
