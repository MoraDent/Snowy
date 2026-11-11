import 'package:flutter/material.dart';

abstract final class SnowyColors {
  static const ink = Color(0xFF183235);
  static const teal = Color(0xFF138A83);
  static const canvas = Color(0xFFF4F8F7);
}

ThemeData buildSnowyTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: SnowyColors.teal,
    brightness: Brightness.light,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: SnowyColors.canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: SnowyColors.canvas,
      foregroundColor: SnowyColors.ink,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE8EFED)),
      ),
    ),
  );
}
