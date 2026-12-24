import 'package:shehnat_ui/shehnat_ui.dart';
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

/// Compatibility entry point; all Investor screens use the shared theme.
ThemeData shehnatLightTheme() => investorTheme();

/// Fill all Material typography roles used by Investor with the supplied
/// Modern V2 families, including headline amounts and navigation labels.
ThemeData investorTheme({bool mint = false}) {
  final base = shehnatTheme(mint: mint);
  // Investor-only accessible variants. Shared package and Deal Broker
  // retain their existing palette until separately reviewed.
  final original = mint ? ShehnatTokens.mint : ShehnatTokens.light;
  final t = mint
      ? original.copyWith(
          inkMuted: const Color(0xFFCAE7D0),
          lineStrong: const Color(0xFF8FC29E),
          statusPositive: const Color(0xFFA0E6B2),
          statusAttention: const Color(0xFFFFD588),
          statusNegative: const Color(0xFFFFC8C0),
        )
      : original.copyWith(
          inkMuted: const Color(0xFF58655D),
          statusPositive: const Color(0xFF226540),
          statusAttention: const Color(0xFF86520E),
        );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.control),
        borderSide: BorderSide(color: color, width: width),
      );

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
    extensions: [t],
    colorScheme: base.colorScheme.copyWith(
      onSurfaceVariant: t.inkMuted,
      outline: t.lineStrong,
      error: t.statusNegative,
      onError: t.onStatusNegative,
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      border: border(t.lineStrong),
      enabledBorder: border(t.lineStrong),
      focusedBorder: border(t.focusRing, 2),
      errorBorder: border(t.statusNegative),
      focusedErrorBorder: border(t.statusNegative, 2),
      hintStyle: complete.bodyLarge?.copyWith(color: t.inkMuted),
    ),
    chipTheme: base.chipTheme.copyWith(side: BorderSide(color: t.lineStrong)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: base.outlinedButtonTheme.style?.copyWith(
        side: WidgetStatePropertyAll(BorderSide(color: t.lineStrong)),
      ),
    ),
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
