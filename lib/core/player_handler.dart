import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

import 'audio_ops.dart';
import 'store.dart';

/// Connects the player to the lock screen, notification and media keys.
class PlayerHandler extends BaseAudioHandler with SeekHandler {
  final player = Player();

  bool _restoring = false;
  String? _counted;
  bool shuffle = false;
  PlaylistMode mode = PlaylistMode.none;

  /// Goes up whenever the screens should redraw.
  final ticks = ValueNotifier<int>(0);

  Future<void> playList(List<String> list, int index) async {
    await player.open(Playlist(
        [for (final s in list) Media(s, extras: {'path': s})],
        index: index));
    if (shuffle) await player.setShuffle(true);
  }

  Future<void> enqueue(String path) =>
      player.add(Media(path, extras: {'path': path}));

  Future<void> toggleShuffle() async {
    shuffle = !shuffle;
    ticks.value++;
    await player.setShuffle(shuffle);
  }

  Future<void> nextRepeatMode() async {
    mode = PlaylistMode.values[(mode.index + 1) % 3];
    ticks.value++;
    await player.setPlaylistMode(mode);
  }

  void _countPlay() {
    final path = currentPath;
    if (!player.state.playing || path == null || path == _counted) return;
    _counted = path;
    store.played(path);
  }
  Timer? _sleep;

  /// Pauses after [after]; null cancels the timer.
  void sleepAfter(Duration? after) {
    _sleep?.cancel();
    _sleep = after == null ? null : Timer(after, pause);
  }

  /// Returns false if this player build cannot apply the equalizer.
  Future<bool> applyEqualizer() async {
    final filters = equalizerFilters(store.eq[0], store.eq[1], store.eq[2]);
    final native = player.platform;
    if (native is! NativePlayer) return false;
    final value = filters.isEmpty ? '' : 'lavfi=[${filters.join(',')}]';
    try {
      await native.setProperty('af', value);
      return value.isEmpty || (await native.getProperty('af')).isNotEmpty;
    } catch (_) {
      return false;
    }
  }
  DateTime _savedAt = DateTime.now();

  PlayerHandler() {
    player.stream.position.listen((_) {
      ticks.value++;
      if (DateTime.now().difference(_savedAt).inSeconds >= 5) _remember();
    });
    player.stream.playing.listen((playing) async {
      if (playing) await (await AudioSession.instance).setActive(true);
      ticks.value++;
      _broadcast();
      _countPlay();
      _remember();
    });
    player.stream.playlist.listen((_) {
      ticks.value++;
      _update();
      _countPlay();
      _remember();
    });
    player.stream.duration.listen((_) {
      ticks.value++;
      _update();
    });
    player.stream.buffering.listen((_) => _broadcast());
    player.stream.completed.listen((_) => _broadcast());
    _watchInterruptions();
  }

  /// Pause for phone calls and when headphones are unplugged.
  Future<void> _watchInterruptions() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    session.interruptionEventStream.listen((e) {
      if (e.begin && e.type != AudioInterruptionType.duck) player.pause();
    });
    session.becomingNoisyEventStream.listen((_) => player.pause());
  }

  String? get currentPath {
    final list = player.state.playlist;
    if (list.index < 0 || list.index >= list.medias.length) return null;
    return list.medias[list.index].extras?['path'] as String?;
  }

  Future<void> _update() async {
    final path = currentPath;
    _broadcast();
    if (path == null) return;
    await store.readTags(path);
    final art = await store.art(path);
    if (path != currentPath) return; // The song changed while reading.
    mediaItem.add(MediaItem(
      id: path,
      title: store.title(path),
      artist: store.artist(path),
      album: store.album(path),
      artUri: art == null ? null : Uri.file(art),
      duration: player.state.duration,
    ));
  }

  void _remember() {
    final medias = player.state.playlist.medias;
    if (_restoring || medias.isEmpty) return;
    _savedAt = DateTime.now();
    store.queue = [for (final m in medias) m.extras?['path'] as String];
    store.index = player.state.playlist.index;
    store.positionMs = player.state.position.inMilliseconds;
    store.save();
  }

  /// Loads the last queue, paused at the last position.
  Future<void> restore() async {
    // Do not replace a song the user has already started.
    if (player.state.playlist.medias.isNotEmpty) return;
    if (store.index < 0 || store.index >= store.queue.length) return;
    final current = store.queue[store.index];
    final list = store.queue.where((s) => File(s).existsSync()).toList();
    final at = list.indexOf(current);
    if (at < 0) return;
    final position = Duration(milliseconds: store.positionMs);
    _restoring = true;
    try {
      final loaded = player.stream.duration
          .firstWhere((d) => d > Duration.zero)
          .timeout(const Duration(seconds: 5));
      await player.open(
          Playlist([for (final s in list) Media(s, extras: {'path': s})],
              index: at),
          play: false);
      await loaded;
      await seek(position);
    } catch (_) {
      // The song still loads, just from the beginning.
    } finally {
      _restoring = false;
    }
  }

  void _broadcast([Duration? position]) {
    final s = player.state;
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        s.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: s.playlist.medias.isEmpty
          ? AudioProcessingState.idle
          : s.buffering
              ? AudioProcessingState.buffering
              : AudioProcessingState.ready,
      playing: s.playing,
      updatePosition: position ?? s.position,
      speed: s.rate,
      queueIndex: s.playlist.index,
    ));
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) async {
    await player.seek(position);
    _broadcast(position);
  }

  @override
  Future<void> skipToNext() => player.next();

  @override
  Future<void> skipToPrevious() => player.previous();

  @override
  Future<void> stop() async {
    await player.stop();
    _broadcast();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!player.state.playing) await stop();
  }
}
