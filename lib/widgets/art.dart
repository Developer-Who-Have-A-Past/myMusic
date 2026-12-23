import 'dart:io';

import 'package:flutter/material.dart';

import '../core/store.dart';

/// Cover image of a song, or a grey music note.
class Art extends StatelessWidget {
  const Art(this.path, {super.key, this.size, this.radius = 12});
  final String? path;
  final double? size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget empty() => const ColoredBox(
        color: Color(0xFFE2DDD6),
        child: Center(child: Icon(Icons.music_note, color: Colors.white)));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: path == null
            ? empty()
            : FutureBuilder<String?>(
                key: ValueKey(path),
                future: store.art(path!),
                builder: (_, snap) => snap.data == null
                    ? empty()
                    : Image.file(File(snap.data!), fit: BoxFit.cover),
              ),
      ),
    );
  }
}
