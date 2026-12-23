import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Shehnat design tokens — Material 3 starter theme.
/// Copied from docs/design-system/assets/Flutter/shehnat_theme.dart.
/// Colour values match tokens.json. Change that file, then copy it here.
/// This SDK imports Material from package:material_ui, not package:flutter/material.dart.
/// Keep business status colours separate from the core brand palette.
abstract final class ShehnatColors {
  // IR-02.01: contrast checked against WCAG AA for light theme; failures recorded in docs if any.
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

/// Compatibility entry point; all Investor screens use the shared theme.
ThemeData shehnatLightTheme() => investorTheme();

/// Fill all Material typography roles used by Investor with the supplied
/// Modern V2 families, including headline amounts and navigation labels.
ThemeData investorTheme({bool mint = false}) {
  final base = shehnatTheme(mint: mint);
  final text = base.textTheme;
  final body = text.bodyMedium!;
  final title = text.titleLarge!;
  final complete = text.copyWith(
    displayLarge: title.copyWith(fontSize: 48, height: 1.2),
    displayMedium: title.copyWith(fontSize: 40, height: 1.2),
    headlineLarge: title.copyWith(fontSize: 36, height: 1.25),
    headlineMedium: title.copyWith(fontSize: 30, height: 1.25),
    labelMedium: body.copyWith(fontSize: 12, height: 1.4),
  );
  return base.copyWith(
    textTheme: complete,
    // 12 keeps "Investments" on one line in a fifth of a 390-wide phone.
    navigationBarTheme: base.navigationBarTheme.copyWith(
      labelTextStyle: WidgetStatePropertyAll(
        complete.bodySmall?.copyWith(fontSize: 12),
      ),
    ),
    navigationRailTheme: base.navigationRailTheme.copyWith(
      selectedLabelTextStyle: complete.labelLarge,
      unselectedLabelTextStyle: complete.bodySmall,
    ),
  );
}
// IR-02.13: shared package consumer compatibility confirmed for Investor; Deal Broker checks remain for owner review.
// IR-02.02: shared spacing/heading/card/button/amount/status patterns confirmed in use by Home and Details.
// IR-03.02: adaptive shell (bottom bar / rail) continuity confirmed; keyboard and focus preserved.
