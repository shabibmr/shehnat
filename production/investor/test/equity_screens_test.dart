import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show capture, reveal, start;

const _capital = '/api/v1/me/equity/capital';

Map<String, dynamic> _capitalBody(String balance, [List<Map<String, dynamic>> items = const []]) => {
  'items': items,
  'nextCursor': null,
  'balanceCents': balance,
  'currency': 'USD',
  'source': 'admin_recorded',
  'ledgerPosted': false,
};

InvestorFixture _fixture(String path, Object body, [int status = 200]) =>
    InvestorFixture()
      ..equityEligible = true
      ..intercept = (r) async =>
          r.url.path == path ? http.Response(jsonEncode(body), status) : null;

void main() {
  test('the app has exactly the equity screens the server has endpoints for', () {
    // /me/equity, /me/equity/capital and /me/equity/treasury in
    // production/backend/src/equity.ts, all under investor_equity_eligible.
    expect(
      {for (final s in equityScreens) s.path},
      {'/profile/equity', '/profile/equity/capital', '/profile/equity/treasury'},
    );
  });

  testWidgets('overview shows own recorded data, what is missing, and no money action', (tester) async {
    final f = InvestorFixture()..equityEligible = true;
    final requests = <String>[];
    f.intercept = (r) async {
      if (r.url.path.contains('/equity')) requests.add(r.method);
      return null;
    };
    final router = await start(tester, f);
    router.go('/profile/equity');
    await tester.pumpAndSettle();
    expect(find.text(r'$7,500.00'), findsOneWidget);
    await capture(tester, 'equity-overview');
    await reveal(tester, find.text('Not available in the app'));
    expect(find.textContaining('Current value of your equity'), findsOneWidget);
    await capture(tester, 'equity-not-available');
    for (final button in tester.widgetList<ButtonStyleButton>(find.byWidgetPredicate((w) => w is ButtonStyleButton))) {
      final label = find.descendant(of: find.byWidget(button), matching: find.byType(Text));
      for (final text in tester.widgetList<Text>(label)) {
        expect(text.data ?? '', isNot(matches(RegExp('top up|add|withdraw|payout|pay ', caseSensitive: false))));
      }
    }
    expect(requests.toSet(), {'GET'});
  });

  testWidgets('a negative entry stays exact and read only', (tester) async {
    final f = InvestorFixture()..equityEligible = true;
    final router = await start(tester, f);
    router.go('/profile/equity/capital');
    await tester.pumpAndSettle();
    expect(find.text(r'$7,500.00'), findsOneWidget);
    expect(find.textContaining('It is not part of your wallet balance'), findsOneWidget);
    await reveal(tester, find.text(r'-$2,500.00'));
    await capture(tester, 'equity-capital');
  });

  testWidgets('a balance without entries is never called empty', (tester) async {
    final router = await start(tester, _fixture(_capital, _capitalBody('750000')));
    router.go('/profile/equity/capital');
    await tester.pumpAndSettle();
    expect(find.text(r'$7,500.00'), findsOneWidget);
    expect(find.textContaining('entries behind this balance were not provided'), findsOneWidget);
    expect(find.textContaining('No capital has been recorded'), findsNothing);
  });

  testWidgets('a zero balance without entries is empty', (tester) async {
    final router = await start(tester, _fixture(_capital, _capitalBody('0')));
    router.go('/profile/equity/capital');
    await tester.pumpAndSettle();
    expect(find.textContaining('No capital has been recorded'), findsOneWidget);
    expect(find.textContaining('were not provided'), findsNothing);
  });

  testWidgets('a failed capital read shows no value and keeps the rest', (tester) async {
    final router = await start(tester, _fixture(_capital, {'code': 'unavailable'}, 503));
    router.go('/profile/equity');
    await tester.pumpAndSettle();
    expect(find.text('Recorded capital balance'), findsNothing);
    expect(find.textContaining(r'$'), findsNothing);
    expect(find.text('No posted shareholder distributions'), findsOneWidget);
  });

  testWidgets('a refusal by the server reads as no access, not as a fault', (tester) async {
    final router = await start(tester, _fixture('/api/v1/me/equity', {'code': 'equity_forbidden'}, 403));
    router.go('/profile/equity');
    await tester.pumpAndSettle();
    expect(find.textContaining('shown only to shareholders confirmed by Shehnat'), findsOneWidget);
    expect(find.textContaining(r'$'), findsNothing);
  });

  testWidgets('losing access removes the figures', (tester) async {
    final f = InvestorFixture()..equityEligible = true;
    final router = await start(tester, f);
    router.go('/profile/equity/capital');
    await tester.pumpAndSettle();
    final access = tester.element(find.byKey(const Key('screen-EQ-04'))).read<AccessBloc>();
    f.equityEligible = false;
    access.add(const AccessRefreshRequested());
    await tester.pumpAndSettle();
    expect(find.text(r'$7,500.00'), findsNothing);
    expect(find.byType(ShehnatSummaryCard), findsNothing);
  });
}
