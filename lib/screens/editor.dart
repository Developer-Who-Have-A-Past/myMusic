import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/audio_ops.dart';
import '../core/library.dart';
import '../core/native.dart';
import 'recorder.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.path});
  final String path;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final player = Player();
  final fx = Effects();
  StreamSubscription<Duration>? positions;
  Timeline? timeline;
  double length = 0, playhead = 0, zoom = 1, backgroundVolume = 0.3;
  int selected = 0;
  String format = 'mp3';
  String? wave, background;
  bool loopBackground = true, busy = false, previewingAll = false;

  @override
  void initState() {
    super.initState();
    positions = player.stream.position.listen((d) {
      // In "play all" each clip is a separate item, so keep the line still.
      if (mounted && player.state.playing && !previewingAll) {
        setState(() => playhead = d.inMilliseconds / 1000);
      }
    });
    _load();
  }

  @override
  void dispose() {
    positions?.cancel();
    player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final info = await FFprobeKit.getMediaInformation(widget.path);
    final d =
        double.tryParse(info.getMediaInformation()?.getDuration() ?? '') ?? 0;
    if (!mounted) return;
    if (d <= 0) return _say('Could not read this file.');
    setState(() {
      length = d;
      timeline = Timeline(d);
    });
    final tmp = await getTemporaryDirectory();
    final png = p.join(
        tmp.path, 'wave_${DateTime.now().millisecondsSinceEpoch}.png');
    if (await _ffmpeg(waveformArgs(widget.path, png)) && mounted) {
      setState(() => wave = png);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _ffmpeg(List<String> args) async {
    final session = await FFmpegKit.executeWithArguments(args);
    return ReturnCode.isSuccess(await session.getReturnCode());
  }

  /// A new file name, so the original is never overwritten.
  Future<String> _out(String tag, [String? ext]) async {
    final dir = await editsDir();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return p.join(dir.path,
        '${p.basenameWithoutExtension(widget.path)}_${tag}_$stamp.${ext ?? format}');
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() => busy = true);
    await player.pause();
    try {
      await job();
    } catch (e) {
      _say('Error: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _export(List<Segment> clips, String out) async {
    final ok = await _ffmpeg(timelineArgs(widget.path, out, clips, fx,
        background: background,
        backgroundVolume: backgroundVolume,
        loopBackground: loopBackground));
    if (!ok) throw Exception('FFmpeg failed');
  }

  void _exportJoined() => _run(() async {
        await _export(timeline!.clips, await _out('edit'));
        _say('Saved in Music/myMusic');
      });

  void _exportEach() => _run(() async {
        final clips = timeline!.clips;
        for (var i = 0; i < clips.length; i++) {
          await _export([clips[i]], await _out('part${i + 1}'));
        }
        _say('Saved ${clips.length} files in Music/myMusic');
      });

  void _ringtone() => _run(() async {
        final out = await _out('ringtone', 'mp3');
        await _export([timeline!.clips[selected]], out);
        final result = await nativeChannel
            .invokeMethod<String>('setRingtone', {'path': out});
        _say(result == 'permission'
            ? 'Allow "Modify system settings", then try again.'
            : 'Ringtone set.');
      });

  Future<String?> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any);
    return r?.files.single.path;
  }

  Future<void> _merge() async {
    final r = await FilePicker.platform
        .pickFiles(allowMultiple: true, type: FileType.any);
    final more = r?.paths.whereType<String>().toList() ?? [];
    if (more.isEmpty) return;
    await _run(() async {
      final out = await _out('merged');
      if (!await _ffmpeg(mergeArgs([widget.path, ...more], out))) {
        throw Exception('FFmpeg failed');
      }
      _say('Saved in Music/myMusic');
    });
  }

  Future<void> _addBackground() async {
    final path = await _pick();
    if (path != null && mounted) {
      setState(() {
        background = path;
        loopBackground = true;
        backgroundVolume = 0.3;
      });
    }
  }

  Future<void> _voiceOver() async {
    await player.pause();
    if (!mounted) return;
    final path = await recordVoice(context);
    if (path != null && mounted) {
      setState(() {
        background = path;
        loopBackground = false;
        backgroundVolume = 1;
      });
    }
  }

  Duration _at(double s) => Duration(milliseconds: (s * 1000).round());

  Future<void> _preview(bool all) async {
    final clips = all ? timeline!.clips : [timeline!.clips[selected]];
    previewingAll = all;
    await player.setRate(fx.speed);
    await player.setVolume((fx.volume * 100).clamp(0, 100));
    await player.open(Playlist([
      for (final c in clips)
        Media(widget.path, start: _at(c.start), end: _at(c.end))
    ]));
  }

  void _edit(void Function(Timeline) change) => setState(() {
        change(timeline!);
        selected = selected.clamp(0, timeline!.clips.length - 1);
      });

  String _time(double s) =>
      '${s ~/ 60}:${(s % 60).toStringAsFixed(1).padLeft(4, '0')}';

  Widget _slider(String label, double value, double min, double max,
          void Function(double) set) =>
      Row(children: [
        SizedBox(width: 90, child: Text(label)),
        Expanded(
          child: Slider(
              value: value, min: min, max: max,
              onChanged: (v) => setState(() => set(v))),
        ),
        SizedBox(width: 40, child: Text(value.toStringAsFixed(1))),
      ]);

  Widget _toggle(String label, bool value, void Function(bool) set) =>
      FilterChip(
          label: Text(label),
          selected: value,
          onSelected: (v) => setState(() => set(v)));

  /// Waveform with clips drawn on it. Tap to place the playhead.
  Widget _timelineView(Timeline t) => LayoutBuilder(builder: (_, box) {
        final width = box.maxWidth * zoom;
        double x(double s) => s / length * width;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: GestureDetector(
            onTapUp: (d) => setState(() {
              playhead =
                  (d.localPosition.dx / width * length).clamp(0.0, length);
              final i = t.indexAt(playhead);
              if (i >= 0) selected = i;
            }),
            child: SizedBox(
              width: width,
              height: 120,
              child: Stack(children: [
                Positioned.fill(
                  child: wave == null
                      ? const Center(child: Text('Loading waveform...'))
                      : Image.file(File(wave!), fit: BoxFit.fill),
                ),
                for (var i = 0; i < t.clips.length; i++)
                  Positioned(
                    left: x(t.clips[i].start),
                    width: x(t.clips[i].end - t.clips[i].start),
                    top: 0,
                    bottom: 0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: i == selected ? Colors.white24 : null,
                        border: Border.all(color: Colors.white70),
                      ),
                      child: Text(' ${i + 1}'),
                    ),
                  ),
                Positioned(
                  left: x(playhead.clamp(0.0, length)),
                  width: 2,
                  top: 0,
                  bottom: 0,
                  child: const ColoredBox(color: Colors.redAccent),
                ),
              ]),
            ),
          ),
        );
      });

  Widget _button(String label, VoidCallback? action) =>
      OutlinedButton(onPressed: busy ? null : action, child: Text(label));

  Widget _heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium));

  @override
  Widget build(BuildContext context) {
    final t = timeline;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.basename(widget.path)),
        actions: [
          IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo),
              onPressed:
                  t != null && t.canUndo ? () => _edit((t) => t.undo()) : null),
          IconButton(
              tooltip: 'Redo',
              icon: const Icon(Icons.redo),
              onPressed:
                  t != null && t.canRedo ? () => _edit((t) => t.redo()) : null),
        ],
      ),
      body: t == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(12), children: [
              if (busy) const LinearProgressIndicator(),
              _timelineView(t),
              _slider('Zoom', zoom, 1, 10, (v) => zoom = v),
              Text(
                  'Clip ${selected + 1} of ${t.clips.length}: '
                  '${_time(t.clips[selected].start)} to '
                  '${_time(t.clips[selected].end)}  |  '
                  'line at ${_time(playhead)}',
                  textAlign: TextAlign.center),
              Wrap(spacing: 8, runSpacing: 4, children: [
                _button('Split here', () => _edit((t) => t.splitAt(playhead))),
                _button('Delete clip', () => _edit((t) => t.delete(selected))),
                _button('Keep only', () => _edit((t) => t.keepOnly(selected))),
                _button('Move left', () => _edit((t) {
                      t.move(selected, -1);
                      if (selected > 0) selected--;
                    })),
                _button('Move right', () => _edit((t) {
                      t.move(selected, 1);
                      if (selected < t.clips.length - 1) selected++;
                    })),
                _button('Play clip', () => _preview(false)),
                _button('Play all', () => _preview(true)),
                _button('Stop', player.pause),
              ]),
              _heading('Second track'),
              Wrap(spacing: 8, runSpacing: 4, children: [
                _button('Add music', _addBackground),
                _button('Record voiceover', _voiceOver),
                _button('Merge after', _merge),
              ]),
              if (background != null) ...[
                ListTile(
                  title: Text(p.basename(background!),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => background = null)),
                ),
                _slider('Level', backgroundVolume, 0, 2,
                    (v) => backgroundVolume = v),
              ],
              _heading('Effects (applied on export)'),
              _slider('Speed', fx.speed, 0.5, 2, (v) => fx.speed = v),
              _slider('Volume', fx.volume, 0, 3, (v) => fx.volume = v),
              _slider('Fade in (s)', fx.fadeIn, 0, 10, (v) => fx.fadeIn = v),
              _slider('Fade out (s)', fx.fadeOut, 0, 10, (v) => fx.fadeOut = v),
              _slider('Bass (dB)', fx.bass, -12, 12, (v) => fx.bass = v),
              _slider('Mid (dB)', fx.mid, -12, 12, (v) => fx.mid = v),
              _slider('Treble (dB)', fx.treble, -12, 12, (v) => fx.treble = v),
              Wrap(spacing: 8, children: [
                _toggle('Reverse', fx.reverse, (v) => fx.reverse = v),
                _toggle('Normalize', fx.normalize, (v) => fx.normalize = v),
                _toggle('Noise reduce', fx.denoise, (v) => fx.denoise = v),
                _toggle('Remove silence', fx.removeSilence,
                    (v) => fx.removeSilence = v),
              ]),
              _heading('Export'),
              DropdownButtonFormField<String>(
                value: format,
                decoration: const InputDecoration(labelText: 'Save as'),
                items: [
                  for (final f in outputFormats)
                    DropdownMenuItem(value: f, child: Text(f.toUpperCase()))
                ],
                onChanged: (v) => setState(() => format = v!),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                _button('Save as one file', _exportJoined),
                _button('Save each clip', _exportEach),
                if (Platform.isAndroid)
                  _button('Set clip as ringtone', _ringtone),
              ]),
            ]),
    );
  }
}
