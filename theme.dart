import 'package:flutter/material.dart';

const kBg = Color(0xFF08050F);
const kPanel = Color(0xFF15102A);
const kNeon = Color(0xFF00E5FF);
const kPink = Color(0xFFFF2D95);

ThemeData djTheme() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: kBg,
      colorScheme: const ColorScheme.dark(
        primary: kNeon,
        secondary: kPink,
        surface: kPanel,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: kBg,
        elevation: 0,
        centerTitle: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: kPanel,
        indicatorColor: kNeon.withOpacity(0.25),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: kNeon,
        thumbColor: kPink,
        inactiveTrackColor: Color(0xFF2A2250),
      ),
    );

String fmt(Duration d) {
  final s = d.inSeconds;
  final m = s ~/ 60;
  final r = s % 60;
  return '$m:${r.toString().padLeft(2, '0')}';
}
