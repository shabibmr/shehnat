import 'package:material_ui/material_ui.dart';

/// Shehnat design tokens — Material 3 starter theme.
/// Copied from docs/design-system/assets/Flutter/shehnat_theme.dart.
/// Colour values match tokens.json. Change that file, then copy it here.
/// This SDK imports Material from package:material_ui, not package:flutter/material.dart.
/// Keep business status colours separate from the core brand palette.
abstract final class ShehnatColors {
  static const emerald = Color(0xFF06503A);
  static const gold = Color(0xFFBD9E41);
  static const deepEmerald = Color(0xFF043B2B);
  static const ivory = Color(0xFFF7F8F5);
  static const white = Color(0xFFFFFFFF);
  static const charcoal = Color(0xFF202923);
  static const muted = Color(0xFF66736B);
  static const sage = Color(0xFFE7EDE8);
  static const border = Color(0xFFDCE3DD);
  static const success = Color(0xFF287A52);
  static const warning = Color(0xFFA66B16);
  static const danger = Color(0xFFB33A36);
}

ThemeData shehnatLightTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: ShehnatColors.emerald,
        brightness: Brightness.light,
      ).copyWith(
        primary: ShehnatColors.emerald,
        onPrimary: ShehnatColors.white,
        secondary: ShehnatColors.gold,
        onSecondary: ShehnatColors.charcoal,
        surface: ShehnatColors.white,
        onSurface: ShehnatColors.charcoal,
        error: ShehnatColors.danger,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: ShehnatColors.ivory,
    dividerColor: ShehnatColors.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: ShehnatColors.ivory,
      foregroundColor: ShehnatColors.charcoal,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: ShehnatColors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ShehnatColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ShehnatColors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ShehnatColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ShehnatColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ShehnatColors.emerald,
        foregroundColor: ShehnatColors.white,
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
  );
}
