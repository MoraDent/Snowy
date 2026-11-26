import 'package:flutter/material.dart';

abstract final class SnowyColors {
  static const ink = Color(0xFF183235);
  static const teal = Color(0xFF138A83);
  static const canvas = Color(0xFFF4F8F7);
  static const darkCanvas = Color(0xFF101919);
  static const darkSurface = Color(0xFF192525);
}

abstract final class SnowyUi {
  static const spaceSmall = 8.0;
  static const spaceMedium = 12.0;
  static const spaceLarge = 16.0;
  static const spaceExtraLarge = 24.0;
  static const cardRadius = 20.0;
  static const controlHeight = 48.0;
  static const wideNavigation = 850.0;
  static const workspaceWidth = 1100.0;
  static const sidebarWidth = 216.0;
  static const titleSize = 20.0;
}

ThemeData buildSnowyTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? SnowyColors.darkSurface : Colors.white;
  final canvas = dark ? SnowyColors.darkCanvas : SnowyColors.canvas;
  final scheme = ColorScheme.fromSeed(
    seedColor: SnowyColors.teal,
    brightness: brightness,
    surface: surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: dark ? scheme.onSurface : SnowyColors.ink,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SnowyUi.cardRadius),
        side: BorderSide(
          color: dark ? scheme.outlineVariant : const Color(0xFFE8EFED),
        ),
      ),
    ),
  );
}
