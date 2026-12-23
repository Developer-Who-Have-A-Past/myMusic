import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'app/theme.dart';
import 'core/player_handler.dart';
import 'core/store.dart';
import 'screens/home_screen.dart';

late final PlayerHandler handler;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  store = await Store.load();
  handler = await AudioService.init(
    builder: PlayerHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.ashishkumar.music_studio.playback',
      androidNotificationChannelName: 'Music playback',
      androidNotificationOngoing: true,
    ),
  );
  await handler.applyEqualizer();
  runApp(MaterialApp(
    title: 'myMusic',
    debugShowCheckedModeBanner: false,
    theme: lightTheme,
    home: HomeScreen(openWith: args.isEmpty ? null : args.first),
  ));
}
