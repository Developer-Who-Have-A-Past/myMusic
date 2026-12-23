import 'package:flutter/material.dart';

/// Fixed-height list with a letter strip on the right for quick jumps.
class AzList extends StatefulWidget {
  const AzList({
    super.key,
    required this.count,
    required this.itemBuilder,
    this.label,
  });
  final int count;
  final IndexedWidgetBuilder itemBuilder;

  /// Name used for the letter strip; null hides the strip.
  final String Function(int)? label;
  static const rowHeight = 72.0;

  @override
  State<AzList> createState() => _AzListState();
}

class _AzListState extends State<AzList> {
  final controller = ScrollController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final first = <String, int>{};
    if (widget.label != null && widget.count > 15) {
      for (var i = 0; i < widget.count; i++) {
        final name = widget.label!(i).trim();
        var letter = name.isEmpty ? '#' : name.substring(0, 1).toUpperCase();
        if (!RegExp(r'[A-Z]').hasMatch(letter)) letter = '#';
        first.putIfAbsent(letter, () => i);
      }
    }
    final letters = first.keys.toList();

    void jump(double y, double height) {
      if (!controller.hasClients) return;
      final i = (y / height * letters.length).floor();
      final row = first[letters[i.clamp(0, letters.length - 1)]]!;
      controller.jumpTo((row * AzList.rowHeight)
          .clamp(0.0, controller.position.maxScrollExtent));
    }

    return Row(children: [
      Expanded(
        child: ListView.builder(
          controller: controller,
          itemExtent: AzList.rowHeight,
          itemCount: widget.count,
          itemBuilder: widget.itemBuilder,
        ),
      ),
      if (letters.length > 1)
        LayoutBuilder(builder: (_, box) {
          return GestureDetector(
            onTapDown: (d) => jump(d.localPosition.dy, box.maxHeight),
            onVerticalDragUpdate: (d) =>
                jump(d.localPosition.dy, box.maxHeight),
            child: Container(
              width: 20,
              height: box.maxHeight,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                  color: const Color(0x11000000),
                  borderRadius: BorderRadius.circular(10)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(children: [
                  for (final l in letters)
                    Padding(
                      padding: const EdgeInsets.all(2),
                      child: Text(l, style: const TextStyle(fontSize: 11)),
                    ),
                ]),
              ),
            ),
          );
        }),
    ]);
  }
}
