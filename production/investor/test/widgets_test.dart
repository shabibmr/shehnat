import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/shared.dart';

void main() {
  testWidgets('money, status and figure row show the words and the amount', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            MoneyText(cents: '1050'),
            MoneyText(cents: 'nope'),
            StatusLine(label: 'KYC pending', tone: StatusTone.warning),
            FigureRow(label: 'Raised', cents: '1000000'),
          ],
        ),
      ),
    );

    expect(find.text('\$10.50'), findsOneWidget);
    expect(find.text('Amount unavailable'), findsOneWidget);
    expect(find.text('nope'), findsNothing);
    expect(find.text('KYC pending'), findsOneWidget);
    expect(find.text('Raised'), findsOneWidget);
    expect(find.text('\$10,000.00'), findsOneWidget);
  });

  testWidgets('listing and transaction rows use the shared money text', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            ListingRow(
              listing: const ListingSummary(
                id: 'listing-1',
                name: 'Cardamom',
                categoryId: 'cat-1',
                originCountryId: 'IN',
                destinationCountryId: 'AE',
                fundingTargetCents: '2500000',
                expectedSaleCents: '3000000',
                minimumInvestmentCents: '10000',
                managerCapitalPct: '20.00',
                investorProfitPct: '70.00',
                cycleDays: 45,
                stage: 2,
              ),
              onTap: () => tapped = true,
            ),
            const TransactionRow(
              transaction: WalletTransaction(
                id: 'txn-1',
                kind: 'wallet_credit',
                postedAt: '2026-12-10T00:00:00.000Z',
                amountCents: '-250',
                accountKind: 'wallet',
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.text('Cardamom'), findsOneWidget);
    expect(find.text('Stage 2'), findsOneWidget);
    expect(find.text('\$25,000.00'), findsOneWidget);
    expect(find.text('wallet_credit'), findsOneWidget);
    expect(find.text('-\$2.50'), findsOneWidget);
    await tester.tap(find.text('Cardamom'));
    expect(tapped, isTrue);
  });

  testWidgets('async body shows loading, safe user feedback, or the empty words', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const AsyncBody(
          loading: true,
          empty: false,
          emptyMessage: 'Nothing here',
          child: Text('Ready'),
        ),
      ),
    );
    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('Ready'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        AsyncBody(
          loading: false,
          error: ApiException(403, 'investor_required'),
          empty: false,
          emptyMessage: 'Nothing here',
          child: const Text('Ready'),
        ),
      ),
    );
    expect(find.text('An approved investor account is required. Check your verification status.'), findsOneWidget);
    expect(find.text('investor_required'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        const AsyncBody(
          loading: false,
          empty: true,
          emptyMessage: 'No wallet statement loaded.',
          child: Text('Ready'),
        ),
      ),
    );
    expect(find.text('No wallet statement loaded.'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const AsyncBody(
          loading: false,
          empty: false,
          emptyMessage: 'No wallet statement loaded.',
          child: Text('Ready'),
        ),
      ),
    );
    expect(find.text('Ready'), findsOneWidget);
  });
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: shehnatLightTheme(),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}
