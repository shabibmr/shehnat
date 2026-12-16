import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/trade_art.dart';

Widget frame(Widget body, {bool mint = false, double scale = 1}) =>
    MaterialApp(theme: shehnatTheme(mint: mint), home: Scaffold(
      body: MediaQuery(data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: SingleChildScrollView(child: body)),
    ));

void main() {
  test('exact signed integer cents survive presentation', () {
    expect(investorDisplayMoney('USD','-101'), r'-$1.01');
    expect(investorDisplayMoney('USD','9007199254740993'), r'$90071992547409.93');
    expect(investorDisplayMoney('EUR','101'), 'EUR 1.01');
  });

  for (final mint in [false,true]) {
    testWidgets('Dimensions state gallery, theme mint=$mint', (tester) async {
      await tester.pumpWidget(frame(Wrap(children: [
        for (final art in ShehnatArt.values) ShehnatIllustration(art, size: 64),
        for (final art in InvestorDimension.values) InvestorDimensionArt(art, size: 64),
        const InvestorDimensionArt(InvestorDimension.guide, enabled: false),
        const InvestorDimensionArt(InvestorDimension.guide, onSignature: true),
        for (final commodity in ['rice','coffee','textile','oil','fruit','pulses','unknown'])
          CommodityArt(name: commodity),
      ]), mint: mint));
      expect(tester.takeException(), isNull);
      expect(find.byType(InvestorDimensionArt), findsAtLeastNWidgets(InvestorDimension.values.length));
    });

    testWidgets('paired figures align and retain precision, mint=$mint', (tester) async {
      for (final scale in [1.0,2.0]) {
        await tester.pumpWidget(frame(Center(child: SizedBox(width: scale == 1 ? 600 : 272,
          child: InvestorPairedGroup(
            first: const InvestorMoneyFact(label: 'Recorded amount', cents: '9007199254740993', currency: 'USD'),
            second: const InvestorMoneyFact(label: 'Loss recorded', cents: '-101', currency: 'USD'),
          ),
        )), mint: mint, scale: scale));
        expect(tester.takeException(), isNull);
        final value = tester.widget<Text>(find.text(r'$90071992547409.93'));
        expect(value.textAlign, TextAlign.right);
        expect(value.textDirection, TextDirection.ltr);
        expect(value.style?.fontFeatures, contains(const ui.FontFeature.tabularFigures()));
        expect(find.text(r'-$1.01'), findsOneWidget);
        final a = tester.getRect(find.byType(InvestorMoneyFact).first);
        final b = tester.getRect(find.byType(InvestorMoneyFact).last);
        expect(a.width, closeTo(b.width,.01));
        if (scale == 1) { expect(a.top, b.top); }
        else { expect(b.top, greaterThan(a.bottom)); }
      }
    });
  }
}
