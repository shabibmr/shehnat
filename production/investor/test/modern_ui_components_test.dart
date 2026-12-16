import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: shehnatTheme(),
      home: Scaffold(
        body: Directionality(
          textDirection: direction,
          child: SingleChildScrollView(child: child),
        ),
      ),
    );

void main() {
  test('modern light preserves brand colors and theme shapes', () {
    final theme = shehnatTheme();
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF7F8F5));
    expect(theme.colorScheme.primary, const Color(0xFF06503A));
    expect(theme.colorScheme.secondary, const Color(0xFFBD9E41));
    expect(theme.cardTheme.elevation, 0);
    expect(
      theme.inputDecorationTheme.floatingLabelBehavior,
      FloatingLabelBehavior.always,
    );
    expect(
      shehnatTheme(mint: true).colorScheme.primary,
      ShehnatTokens.mint.primary,
    );
  });

  testWidgets('loading button and disabled shortcut cannot invoke callbacks',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(_host(Column(children: [
      ShehnatButton(
        label: 'Confirm',
        loading: true,
        onPressed: () => calls++,
      ),
      const ShehnatQuickAction(
        label: 'Unavailable',
        icon: Icons.account_balance_wallet_outlined,
        onPressed: null,
      ),
      ShehnatQuickAction(
        label: 'Open',
        icon: Icons.home_outlined,
        onPressed: () => calls++,
      ),
    ])));
    await tester.tap(find.text('Confirm — loading'));
    await tester.tap(find.text('Unavailable'));
    expect(calls, 0);
    await tester.tap(find.text('Open'));
    expect(calls, 1);
  });

  testWidgets('funding progress retains exact percentage and rejects invalid data',
      (tester) async {
    for (final points in <int?>[null, -1, 10001]) {
      await tester.pumpWidget(_host(ShehnatFundingProgress(
        basisPoints: points,
        label: 'Funding',
        unavailableLabel: 'Funding unavailable',
      )));
      expect(find.text('Funding unavailable'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    }
    await tester.pumpWidget(_host(const ShehnatFundingProgress(
      basisPoints: 6425,
      label: 'Funding',
      unavailableLabel: 'Funding unavailable',
    )));
    expect(find.text('64.25%'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      ).value,
      closeTo(0.6425, 0.000001),
    );
  });

  testWidgets('RTL financial amounts remain LTR with source and date',
      (tester) async {
    await tester.pumpWidget(_host(
      const ShehnatMoneyRow(
        label: 'Fee',
        amount: '87.60',
        currency: 'USD',
        asOf: '16 Dec 2026',
        source: 'Sample receipt',
        kind: ShehnatMoneyKind.deduction,
      ),
      direction: TextDirection.rtl,
    ));
    final amount = find.text('− USD 87.60');
    expect(amount, findsOneWidget);
    expect(tester.widget<Text>(amount).textDirection, TextDirection.ltr);
    expect(find.text('16 Dec 2026 · Sample receipt'), findsOneWidget);
  });

  testWidgets('field preserves label and exposes read-only and obscure states',
      (tester) async {
    await tester.pumpWidget(_host(const ShehnatTextField(
      label: 'Reference',
      readOnly: true,
      obscureText: true,
    )));
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.readOnly, isTrue);
    expect(field.obscureText, isTrue);
    expect(field.decoration?.floatingLabelBehavior, FloatingLabelBehavior.always);
    expect(find.text('Reference'), findsOneWidget);
  });
}
