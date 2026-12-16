import 'package:material_ui/material_ui.dart';
import 'tokens.dart';

/// Light is the investor app default; Mint is the separately supplied brand theme.
ThemeData shehnatTheme({bool mint = false, bool arabic = false}) {
  final t = mint ? ShehnatTokens.mint : ShehnatTokens.light;
  final family = arabic ? 'IBM Plex Sans Arabic' : 'Inter';
  TextStyle style(
    double size,
    double height, {
    bool heading = false,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: heading && !arabic ? 'Manrope' : family,
    package: 'shehnat_ui',
    fontSize: size,
    height: height / size,
    fontWeight: weight,
    color: t.ink,
  );
  final text = TextTheme(
    displaySmall: style(40, 48, heading: true, weight: FontWeight.w600),
    headlineSmall: style(24, 36, heading: true, weight: FontWeight.w600),
    titleLarge: style(20, 28, heading: true, weight: FontWeight.w600),
    titleMedium: style(18, 28, heading: true, weight: FontWeight.w600),
    bodyLarge: style(16, arabic ? 28 : 24),
    bodyMedium: style(14, 20),
    bodySmall: style(13, 18, weight: FontWeight.w500),
    labelLarge: style(14, 20, weight: FontWeight.w600),
    labelSmall: style(12, 16, weight: FontWeight.w600),
  );
  final scheme = ColorScheme(
    brightness: mint ? Brightness.dark : Brightness.light,
    primary: t.primary,
    onPrimary: t.onPrimary,
    primaryContainer: t.signatureBg,
    onPrimaryContainer: t.signatureInk,
    secondary: t.signatureAccent,
    onSecondary: t.onSignatureAccent,
    secondaryContainer: t.surfaceSubtle,
    onSecondaryContainer: t.ink,
    tertiary: t.accentText,
    onTertiary: t.bg,
    tertiaryContainer: t.surfaceSubtle,
    onTertiaryContainer: t.ink,
    error: t.statusNegative,
    onError: t.onStatusNegative,
    errorContainer: t.surfaceSubtle,
    onErrorContainer: t.ink,
    surface: t.surface,
    onSurface: t.ink,
    onSurfaceVariant: t.inkMuted,
    surfaceDim: t.bg,
    surfaceBright: t.surface,
    surfaceContainerLowest: t.bg,
    surfaceContainerLow: t.surface,
    surfaceContainer: t.surface,
    surfaceContainerHigh: t.surfaceSubtle,
    surfaceContainerHighest: t.surfaceSubtle,
    outline: t.lineStrong,
    outlineVariant: t.line,
    inverseSurface: t.signatureBg,
    onInverseSurface: t.signatureInk,
    inversePrimary: t.signatureAccent,
    shadow: Colors.transparent,
    scrim: Colors.black,
    surfaceTint: Colors.transparent,
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.control),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: text,
    extensions: [t],
    scaffoldBackgroundColor: t.bg,
    dividerColor: t.line,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: AppBarTheme(
      backgroundColor: t.bg,
      foregroundColor: t.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.headlineSmall,
    ),
    cardTheme: CardThemeData(
      color: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: t.surface,
      contentPadding: const EdgeInsets.all(16),
      border: border(t.lineStrong),
      enabledBorder: border(t.lineStrong),
      focusedBorder: border(t.focusRing, 2),
      errorBorder: border(t.statusNegative),
      focusedErrorBorder: border(t.statusNegative, 2),
      disabledBorder: border(t.line),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: text.bodyLarge,
      hintStyle: text.bodyLarge?.copyWith(color: t.inkMuted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: t.primary,
        foregroundColor: t.onPrimary,
        elevation: 0,
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ShehnatRadius.control)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: t.primary,
        textStyle: text.labelLarge,
        side: BorderSide(color: t.lineStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.control),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: t.primary,
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.control),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: t.surface,
      indicatorColor: t.surfaceSubtle,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStatePropertyAll(text.bodySmall),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ShehnatRadius.panel)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: t.surface,
      selectedColor: t.surfaceSubtle,
      labelStyle: text.bodyMedium,
      side: BorderSide(color: t.lineStrong),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ShehnatRadius.control)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
  );
}
