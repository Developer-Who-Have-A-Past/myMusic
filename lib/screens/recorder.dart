import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../core/library.dart';

/// Records from the microphone until the user presses Stop.
/// Returns the saved file, or null if cancelled or not allowed.
Future<String?> recordVoice(BuildContext context) async {
  final recorder = AudioRecorder();
  try {
    if (!await recorder.hasPermission()) return null;
    final path = p.join((await editsDir()).path,
        'voice_${DateTime.now().millisecondsSinceEpoch}.wav');
    await recorder.start(const RecordConfig(encoder: AudioEncoder.wav),
        path: path);
    if (!context.mounted) return null;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('Recording...'),
        actions: [
          FilledButton.icon(
              onPressed: () => Navigator.pop(c),
              icon: const Icon(Icons.stop),
              label: const Text('Stop')),
        ],
      ),
    );
    return await recorder.stop();
  } finally {
    await recorder.dispose();
  }
}
