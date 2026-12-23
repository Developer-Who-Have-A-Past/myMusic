// Builds FFmpeg argument lists. Pure Dart, no Flutter imports.
const audioExtensions = <String>{
  'mp3', 'm4a', 'm4b', 'aac', 'wav', 'flac', 'ogg', 'oga', 'opus', 'wma',
  'amr', 'aiff', 'aif', 'ape', 'wv', 'mka', 'ac3', 'eac3', 'dts', 'caf', 'au',
  'ra', 'mp2', 'mpc', 'tta', '3gp', 'weba', 'spx', 'dsf', 'dff', 'shn',
};

const outputFormats = ['mp3', 'm4a', 'wav', 'flac', 'ogg', 'opus'];

List<String> codecFor(String ext) => switch (ext) {
      'mp3' => ['-c:a', 'libmp3lame', '-q:a', '2'],
      'm4a' => ['-c:a', 'aac', '-b:a', '192k'],
      'wav' => ['-c:a', 'pcm_s16le'],
      'flac' => ['-c:a', 'flac'],
      'ogg' => ['-c:a', 'libvorbis', '-q:a', '5'],
      'opus' => ['-c:a', 'libopus', '-b:a', '160k'],
      _ => throw ArgumentError('Unsupported output format: $ext'),
    };

String _s(double seconds) => seconds.toStringAsFixed(3);

class Effects {
  double speed = 1; // 0.5 - 2.0, keeps pitch
  double volume = 1; // 0 - 3
  double fadeIn = 0, fadeOut = 0; // seconds
  bool reverse = false;
  bool normalize = false;
  bool denoise = false;
  bool removeSilence = false;
  double bass = 0, mid = 0, treble = 0; // dB

  List<String> filters() {
    // Silence removal and speed change the length, so fade out is applied
    // on the reversed stream and needs no length calculation.
    return [
      if (denoise) 'afftdn',
      if (removeSilence)
        'silenceremove=start_periods=1:start_threshold=-45dB:'
            'stop_periods=-1:stop_duration=0.5:stop_threshold=-45dB',
      if (reverse) 'areverse',
      if (speed != 1) 'atempo=${_s(speed)}',
      ...equalizerFilters(bass, mid, treble),
      if (normalize) 'loudnorm,aresample=48000',
      if (volume != 1) 'volume=${_s(volume)}',
      if (fadeIn > 0) 'afade=t=in:d=${_s(fadeIn)}',
      if (fadeOut > 0) 'areverse,afade=t=in:d=${_s(fadeOut)},areverse',
    ];
  }
}

const _head = ['-y', '-hide_banner'];
/// Join [clips] of one file in order, apply effects, and optionally mix a
/// second track under it.
List<String> timelineArgs(String input, String output, List<Segment> clips,
    Effects fx, {String? background, double backgroundVolume = 0.3,
    bool loopBackground = true}) {
  if (clips.isEmpty) throw ArgumentError('Nothing to export.');
  final graph = StringBuffer();
  for (var i = 0; i < clips.length; i++) {
    graph.write('[0:a:0]atrim=${_s(clips[i].start)}:${_s(clips[i].end)},'
        'asetpts=PTS-STARTPTS[p$i];');
  }
  for (var i = 0; i < clips.length; i++) {
    graph.write('[p$i]');
  }
  final f = fx.filters();
  graph.write('concat=n=${clips.length}:v=0:a=1,'
      '${f.isEmpty ? 'anull' : f.join(',')}');
  if (background == null) {
    graph.write('[out]');
  } else {
    graph.write('[main];[1:a:0]volume=${_s(backgroundVolume)}[bg];'
        '[main][bg]amix=inputs=2:duration=first:dropout_transition=0:'
        'normalize=0[out]');
  }
  return [
    ..._head, '-i', input,
    if (background != null) ...[
      if (loopBackground) ...['-stream_loop', '-1'],
      '-i', background,
    ],
    '-filter_complex', graph.toString(), '-map', '[out]',
    ...codecFor(output.split('.').last),
    output,
  ];
}

/// Join several files, even with different formats and sample rates.
List<String> mergeArgs(List<String> inputs, String output) {
  if (inputs.length < 2) throw ArgumentError('Pick at least two files.');
  final graph = StringBuffer();
  for (var i = 0; i < inputs.length; i++) {
    graph.write('[$i:a:0]aresample=48000,'
        'aformat=sample_fmts=fltp:channel_layouts=stereo[p$i];');
  }
  for (var i = 0; i < inputs.length; i++) {
    graph.write('[p$i]');
  }
  graph.write('concat=n=${inputs.length}:v=0:a=1[out]');
  return [
    ..._head,
    for (final i in inputs) ...['-i', i],
    '-filter_complex', graph.toString(), '-map', '[out]',
    ...codecFor(output.split('.').last),
    output,
  ];
}

List<String> waveformArgs(String input, String png) => [
      ..._head, '-i', input,
      '-filter_complex',
      '[0:a:0]aformat=channel_layouts=mono,showwavespic=s=4000x200:colors=0x7C4DFF',
      '-frames:v', '1',
      png,
    ];

List<String> equalizerFilters(double bass, double mid, double treble) => [
      if (bass != 0) 'bass=g=${_s(bass)}',
      if (mid != 0) 'equalizer=f=1000:t=o:w=2:g=${_s(mid)}',
      if (treble != 0) 'treble=g=${_s(treble)}',
    ];

class Segment {
  const Segment(this.start, this.end);
  final double start, end;
}

/// The clips being edited, with undo and redo.
class Timeline {
  Timeline(double length) : clips = [Segment(0, length)];
  List<Segment> clips;
  final _undo = <List<Segment>>[];
  final _redo = <List<Segment>>[];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void _change(List<Segment> next) {
    _undo.add(clips);
    _redo.clear();
    clips = next;
  }

  void splitAt(double t) {
    final i = indexAt(t);
    if (i < 0) return;
    final c = clips[i];
    if (t - c.start < 0.1 || c.end - t < 0.1) return;
    _change([...clips]..replaceRange(i, i + 1, [Segment(c.start, t), Segment(t, c.end)]));
  }

  int indexAt(double t) => clips.indexWhere((c) => t >= c.start && t <= c.end);

  void delete(int i) {
    if (clips.length > 1) _change([...clips]..removeAt(i));
  }

  void keepOnly(int i) => _change([clips[i]]);

  void move(int i, int by) {
    final j = i + by;
    if (j < 0 || j >= clips.length) return;
    final next = [...clips];
    next.insert(j, next.removeAt(i));
    _change(next);
  }

  void undo() {
    if (!canUndo) return;
    _redo.add(clips);
    clips = _undo.removeLast();
  }

  void redo() {
    if (!canRedo) return;
    _undo.add(clips);
    clips = _redo.removeLast();
  }
}
