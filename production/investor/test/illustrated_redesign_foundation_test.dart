import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

void main() {
  test('illustration uses only known commodity names; other trades use ship', () {
    expect(tradeIllustration('Coffee shipment'), InvestorIllustration.coffee);
    expect(tradeIllustration('Rice shipment'), InvestorIllustration.rice);
    expect(tradeIllustration('Coffeehouse textiles'), InvestorIllustration.ship);
    expect(tradeIllustration('Unknown'), InvestorIllustration.ship);
  });

  test('pilot navigation labels do not replace canonical product copy', () {
    const copy = InvestorStrings();
    expect([copy.home, copy.navExplore, copy.navInvestments, copy.wallet,
      copy.navAccount], ['Home', 'Explore', 'Investments', 'Wallet', 'Account']);
    expect(copy.shipments, 'Shipments');
    expect(copy.portfolio, 'Portfolio');
    expect(copy.profile, 'Profile');
  });

  testWidgets('art is bounded, decorative and loads from bundled assets', (
    tester,
  ) async {
    expect(InvestorIllustration.values, hasLength(9));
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
