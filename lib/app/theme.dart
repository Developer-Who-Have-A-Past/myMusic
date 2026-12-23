import 'package:flutter/material.dart';

/// Colours taken from the app logo.
const amber = Color(0xFFF28C28);
const navy = Color(0xFF243042);
const plum = Color(0xFF6E5577);
const cream = Color(0xFFF4EFE8);
const paper = Color(0xFFFFFCF8);

final lightTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: amber, surface: paper),
  scaffoldBackgroundColor: cream,
  appBarTheme: const AppBarTheme(
      backgroundColor: cream, foregroundColor: navy, scrolledUnderElevation: 0),
);

/// The editor stays dark so the waveform stands out.
final editorTheme = ThemeData(
  colorScheme:
      ColorScheme.fromSeed(seedColor: amber, brightness: Brightness.dark),
);
