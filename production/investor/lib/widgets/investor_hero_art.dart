import 'package:material_ui/material_ui.dart';

/// Decorative, generated trade artwork. Never represents a recorded shipment,
/// a financial balance, a verification result or a return guarantee.
enum InvestorIllustration {
  ship,
  coffee,
  rice,
  tea,
  spices,
  oils,
  fruit,
  pulses,

  /// Any goods without a picture of their own.
  goods,
  wallet,
  funding,
  calculator,
  tracking,
  verification,
  upload,
  /// Use only for an authoritative confirmed outcome, or a synthetic gallery.
  confirmation,
}

final _goodsArt = {
  InvestorIllustration.coffee: RegExp(r'\bcoffee\b'),
  InvestorIllustration.tea: RegExp(r'\btea\b'),
  InvestorIllustration.rice: RegExp(r'\brice\b'),
  InvestorIllustration.spices: RegExp(
    r'\b(spices?|cardamom|pepper|turmeric|cumin|cinnamon|cloves|saffron)\b',
  ),
  InvestorIllustration.oils: RegExp(
    r'\b((edible|cooking|coconut|palm|olive|sunflower|vegetable) oils?|'
    r'groundnuts?|peanuts?|cashews?|almonds?)\b',
  ),
  InvestorIllustration.fruit: RegExp(r'\b(fruits?|dates|mango(es)?|figs?)\b'),
  InvestorIllustration.pulses: RegExp(
    r'\b(pulses|chickpeas?|lentils?|sugar)\b',
  ),
};

/// The picture for a trade's goods. Its own [name] decides before the wider
/// [category], so tea in "Coffee and tea" is not shown as coffee.
InvestorIllustration tradeIllustration(String name, [String? category]) {
  for (final words in [name, ?category]) {
    for (final MapEntry(key: art, value: pattern) in _goodsArt.entries) {
      if (pattern.hasMatch(words.toLowerCase())) return art;
    }
  }
  return InvestorIllustration.goods;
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
