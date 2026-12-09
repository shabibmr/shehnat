import 'package:flutter/material.dart';

import 'colors.dart';

/// The single Shehnat light theme. Fonts (IBM Plex Sans and Plex Sans Arabic)
/// are added when the font assets land in this package.
ThemeData shehnatTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ShehnatColors.action,
    primary: ShehnatColors.action,
    onPrimary: Colors.white,
    secondary: ShehnatColors.textAccent,
    surface: ShehnatColors.surfaceCard,
    onSurface: ShehnatColors.text,
    error: ShehnatColors.loss,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: ShehnatColors.surfacePage,
  );
}
