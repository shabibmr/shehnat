import 'package:material_ui/material_ui.dart';

/// Decorative, generated trade artwork. Never represents a recorded shipment,
/// a financial balance, a verification result or a return guarantee.
enum InvestorIllustration {
  ship,
  coffee,
  rice,
  wallet,
  calculator,
  tracking,
  verification,
  upload,
  /// Use only for an authoritative confirmed outcome, or a synthetic gallery.
  confirmation,
}

InvestorIllustration tradeIllustration(String name) {
  final lower = name.toLowerCase();
  if (RegExp(r'\bcoffee\b').hasMatch(lower)) {
    return InvestorIllustration.coffee;
  }
  if (RegExp(r'\brice\b').hasMatch(lower)) {
    return InvestorIllustration.rice;
  }
  return InvestorIllustration.ship;
}

class InvestorHeroArt extends StatelessWidget {
  const InvestorHeroArt(this.illustration, {super.key, required this.size});

  final InvestorIllustration illustration;
  final double size;

  static String assetPath(InvestorIllustration illustration) =>
      'assets/redesign/${illustration.name}.webp';

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: Image.asset(
        assetPath(illustration),
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported_outlined),
      ),
    ),
  );
}
