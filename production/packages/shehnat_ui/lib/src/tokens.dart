import 'package:material_ui/material_ui.dart';

@immutable
class ShehnatTokens extends ThemeExtension<ShehnatTokens> {
  const ShehnatTokens({
    required this.focusRing,
    required this.bg,
    required this.surface,
    required this.surfaceSubtle,
    required this.ink,
    required this.inkMuted,
    required this.line,
    required this.lineStrong,
    required this.primary,
    required this.onPrimary,
    required this.primaryHover,
    required this.accentText,
    required this.signatureBg,
    required this.signatureInk,
    required this.signatureMuted,
    required this.signatureAccent,
    required this.onSignatureAccent,
    required this.signatureLine,
    required this.statusPositive,
    required this.statusAttention,
    required this.statusNegative,
    required this.onStatusNegative,
  });
  final Color focusRing;
  final Color bg;
  final Color surface;
  final Color surfaceSubtle;
  final Color ink;
  final Color inkMuted;
  final Color line;
  final Color lineStrong;
  final Color primary;
  final Color onPrimary;
  final Color primaryHover;
  final Color accentText;
  final Color signatureBg;
  final Color signatureInk;
  final Color signatureMuted;
  final Color signatureAccent;
  final Color onSignatureAccent;
  final Color signatureLine;
  final Color statusPositive;
  final Color statusAttention;
  final Color statusNegative;
  final Color onStatusNegative;
  static const light = ShehnatTokens(
    focusRing: Color(0xFF06503A),
    bg: Color(0xFFF7F8F5),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFE7EDE8),
    ink: Color(0xFF202923),
    inkMuted: Color(0xFF66736B),
    line: Color(0xFFDCE3DD),
    lineStrong: Color(0xFF66736B),
    primary: Color(0xFF06503A),
    onPrimary: Color(0xFFFFFFFF),
    primaryHover: Color(0xFF043B2B),
    accentText: Color(0xFF06503A),
    signatureBg: Color(0xFF043B2B),
    signatureInk: Color(0xFFFFFFFF),
    signatureMuted: Color(0xFFE7EDE8),
    signatureAccent: Color(0xFFBD9E41),
    onSignatureAccent: Color(0xFF202923),
    signatureLine: Color(0xFFBD9E41),
    statusPositive: Color(0xFF287A52),
    statusAttention: Color(0xFFA66B16),
    statusNegative: Color(0xFFB33A36),
    onStatusNegative: Color(0xFFFFFFFF),
  );
  static const mint = ShehnatTokens(
    focusRing: Color(0xFFADEBAD),
    bg: Color(0xFF004B23),
    surface: Color(0xFF06522A),
    surfaceSubtle: Color(0xFF14663B),
    ink: Color(0xFFE0F2E9),
    inkMuted: Color(0xFFA8CDB2),
    line: Color(0xFF2E6B48),
    lineStrong: Color(0xFF7DB08E),
    primary: Color(0xFFADEBAD),
    onPrimary: Color(0xFF004B23),
    primaryHover: Color(0xFFE0F2E9),
    accentText: Color(0xFFADEBAD),
    signatureBg: Color(0xFF00361A),
    signatureInk: Color(0xFFE0F2E9),
    signatureMuted: Color(0xFFA8CDB2),
    signatureAccent: Color(0xFFADEBAD),
    onSignatureAccent: Color(0xFF004B23),
    signatureLine: Color(0xFFADEBAD),
    statusPositive: Color(0xFF8FE0A8),
    statusAttention: Color(0xFFF2C46B),
    statusNegative: Color(0xFFFFA59E),
    onStatusNegative: Color(0xFF004B23),
  );
  static ShehnatTokens of(BuildContext context) =>
      Theme.of(context).extension<ShehnatTokens>() ?? light;
  @override
  ShehnatTokens copyWith({
    Color? focusRing,
    Color? bg,
    Color? surface,
    Color? surfaceSubtle,
    Color? ink,
    Color? inkMuted,
    Color? line,
    Color? lineStrong,
    Color? primary,
    Color? onPrimary,
    Color? primaryHover,
    Color? accentText,
    Color? signatureBg,
    Color? signatureInk,
    Color? signatureMuted,
    Color? signatureAccent,
    Color? onSignatureAccent,
    Color? signatureLine,
    Color? statusPositive,
    Color? statusAttention,
    Color? statusNegative,
    Color? onStatusNegative,
  }) => ShehnatTokens(
    focusRing: focusRing ?? this.focusRing,
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    line: line ?? this.line,
    lineStrong: lineStrong ?? this.lineStrong,
    primary: primary ?? this.primary,
    onPrimary: onPrimary ?? this.onPrimary,
    primaryHover: primaryHover ?? this.primaryHover,
    accentText: accentText ?? this.accentText,
    signatureBg: signatureBg ?? this.signatureBg,
    signatureInk: signatureInk ?? this.signatureInk,
    signatureMuted: signatureMuted ?? this.signatureMuted,
    signatureAccent: signatureAccent ?? this.signatureAccent,
    onSignatureAccent: onSignatureAccent ?? this.onSignatureAccent,
    signatureLine: signatureLine ?? this.signatureLine,
    statusPositive: statusPositive ?? this.statusPositive,
    statusAttention: statusAttention ?? this.statusAttention,
    statusNegative: statusNegative ?? this.statusNegative,
    onStatusNegative: onStatusNegative ?? this.onStatusNegative,
  );
  @override
  ShehnatTokens lerp(covariant ShehnatTokens? other, double t) {
    if (other == null) return this;
    return ShehnatTokens(
      focusRing: Color.lerp(focusRing, other.focusRing, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      signatureBg: Color.lerp(signatureBg, other.signatureBg, t)!,
      signatureInk: Color.lerp(signatureInk, other.signatureInk, t)!,
      signatureMuted: Color.lerp(signatureMuted, other.signatureMuted, t)!,
      signatureAccent: Color.lerp(signatureAccent, other.signatureAccent, t)!,
      onSignatureAccent: Color.lerp(
        onSignatureAccent,
        other.onSignatureAccent,
        t,
      )!,
      signatureLine: Color.lerp(signatureLine, other.signatureLine, t)!,
      statusPositive: Color.lerp(statusPositive, other.statusPositive, t)!,
      statusAttention: Color.lerp(statusAttention, other.statusAttention, t)!,
      statusNegative: Color.lerp(statusNegative, other.statusNegative, t)!,
      onStatusNegative: Color.lerp(
        onStatusNegative,
        other.onStatusNegative,
        t,
      )!,
    );
  }
}

abstract final class ShehnatSpace {
  static const space1 = 8.0;
  static const space2 = 16.0;
  static const space3 = 24.0;
  static const space4 = 32.0;
  static const space5 = 40.0;
  static const space6 = 48.0;
  static const space8 = 64.0;
  static const space10 = 80.0;
  static const gridMargin = 120.0;
  static const touchTargetMin = 44.0;
}

abstract final class ShehnatRadius {
  static const control = 8.0, card = 12.0, panel = 20.0;
}
