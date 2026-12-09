import 'package:flutter/painting.dart';

/// Semantic colours from prototypes/web-demo/tokens.css (docs/design-system.md).
/// Use these names, not raw hex values, in app code.
abstract final class ShehnatColors {
  static const action = Color(0xFF06503A); // green-800, brand green
  static const actionHover = Color(0xFF0B6A4D); // green-700
  static const actionPress = Color(0xFF03301F); // green-900
  static const actionSubtle = Color(0xFFF0F6F2); // green-50
  static const surfacePage = Color(0xFFF7F4EC); // sand-100
  static const surfaceCard = Color(0xFFFFFFFF);
  static const surfaceSunken = Color(0xFFEFE9DC); // sand-200
  static const disabled = Color(0xFFE4DDCD); // sand-300
  static const text = Color(0xFF14231C); // ink-900
  static const textMuted = Color(0xFF6B6458); // stone-600
  static const textAccent = Color(0xFF7E6224); // gold-700, only gold allowed as text on light
  static const accentOnBrand = Color(0xFFD9C28A); // gold-300
  static const accentSubtle = Color(0xFFF4ECD8); // gold-100
  static const gain = Color(0xFF2F7D1F);
  static const gainBg = Color(0xFFEEF6E9);
  static const loss = Color(0xFFB42318);
  static const lossBg = Color(0xFFFDEDEB);
}
