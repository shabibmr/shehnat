import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

void main() {
  test('illustration uses the goods’ own name, then the category, then plain goods', () {
    expect(tradeIllustration('Coffee shipment'), InvestorIllustration.coffee);
    expect(tradeIllustration('Rice shipment'), InvestorIllustration.rice);
    for (final (name, category, art) in [
      ('Black tea', 'Coffee and tea', InvestorIllustration.tea),
      ('Robusta beans', 'Coffee and tea', InvestorIllustration.coffee),
      ('Black pepper', null, InvestorIllustration.spices),
      ('Palm cooking oil', null, InvestorIllustration.oils),
      ('Shelled groundnuts', null, InvestorIllustration.oils),
      ('Medjool dates', null, InvestorIllustration.fruit),
      ('Refined sugar', null, InvestorIllustration.pulses),
      ('Coffeehouse textiles', null, InvestorIllustration.goods),
      ('Engine oil', null, InvestorIllustration.goods),
    ]) {
      expect(tradeIllustration(name, category), art, reason: name);
    }
  });

  test('pilot navigation labels do not replace canonical product copy', () {
    const copy = InvestorStrings();
    expect([copy.home, copy.navExplore, copy.navInvestments, copy.wallet,
      copy.navAccount], ['Home', 'Opportunities', 'Shipments', 'Wallet', 'Account']);
    expect(copy.shipments, 'Shipments');
    expect(copy.portfolio, 'Portfolio');
    expect(copy.profile, 'Profile');
  });

  testWidgets('art is bounded, decorative and loads from bundled assets', (
    tester,
  ) async {
    expect(InvestorIllustration.values, hasLength(15));
    final handle = tester.ensureSemantics();
    for (final illustration in InvestorIllustration.values) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: InvestorHeroArt(
          illustration, size: 96,
        ))),
      ));
      final image = find.byType(Image);
      expect(tester.getSize(image), const Size(96, 96));
      expect(tester.widget<Image>(image).excludeFromSemantics, isTrue);
      await tester.runAsync(() async {
        await precacheImage(AssetImage(InvestorHeroArt.assetPath(illustration)),
          tester.element(image));
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.image_not_supported_outlined), findsNothing);
    }
    handle.dispose();
  });
}
