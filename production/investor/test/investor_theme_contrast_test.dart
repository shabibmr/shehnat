import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

void main() {
  void checkTheme(ThemeData theme) {
    final t = theme.extension<ShehnatTokens>()!;
    for (final surface in [t.bg, t.surface, t.surfaceSubtle]) {
      for (final ink in [
        t.ink,
        t.inkMuted,
        t.primary,
        t.accentText,
        t.statusPositive,
        t.statusAttention,
        t.statusNegative,
      ]) {
        expect(_contrast(ink, surface), greaterThanOrEqualTo(4.5));
      }
      for (final border in [t.focusRing, t.lineStrong]) {
        expect(_contrast(border, surface), greaterThanOrEqualTo(3));
      }
    }
    for (final pair in [
      (t.signatureInk, t.signatureBg),
      (t.signatureMuted, t.signatureBg),
      (t.signatureAccent, t.signatureBg),
      (t.onPrimary, t.primary),
      (t.onSignatureAccent, t.signatureAccent),
      (t.onStatusNegative, t.statusNegative),
    ]) {
      expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
    }
    expect(theme.colorScheme.onSurfaceVariant, t.inkMuted);
    expect(theme.colorScheme.error, t.statusNegative);
    expect(theme.colorScheme.outline, t.lineStrong);
  }

  for (final mint in [false, true]) {
    test('Investor appearance mint=$mint uses readable text and control tokens', () {
      checkTheme(investorTheme(mint: mint));
    });
  }
  test('Investor dark theme uses readable text and control tokens', () {
    final dark = investorDarkTheme();
    expect(dark.brightness, Brightness.dark);
    checkTheme(dark);
  });
}
