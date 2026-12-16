import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal, review, click;

void main() {
  testWidgets('confirmation presents submitted revision and rule separately from server receipt', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    await review(tester, router);
    await click(tester, 'Confirm contribution');
    await reveal(tester, find.text('Submitted review revision: version-1', findRichText: true));
    expect(find.text('Submitted rule: listing_settlement · revision 1', findRichText: true), findsOneWidget);
    final card = tester.widget<ShehnatReceiptCard>(find.byType(ShehnatReceiptCard));
    expect(card.referenceLabel, 'Contribution reference');
    expect(card.reference, 'contribution-1');
    expect(find.descendant(of: find.byType(ShehnatReceiptCard),
      matching: find.text('contribution-1', findRichText: true)), findsOneWidget);
    expect(find.text('These are the references sent with the saved request, not a separate server-issued legal agreement receipt.'), findsOneWidget);
    expect(f.writes, 1);
  });

  testWidgets('B06-25 recovered receipt retains submitted historical revision and navigates to its holding', (tester) async {
    final f = InvestorFixture()..approvedVersion = 'version-2'
      ..committed = true
      ..contributionReceiptOverride = {'replayed': true};
    const saved = PendingContribution(
      amountCents: '5000', key: 'saved-receipt',
      review: InvestmentReview('version-1', 'listing_settlement', 1),
    );
    await f.store.write('account-1', fixtureListingId, saved);
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    await reveal(tester, find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await click(tester, 'Retry same contribution');
    expect(find.text('Contribution confirmed'), findsOneWidget);
    expect(find.text('Listing reference: $fixtureListingId', findRichText: true), findsOneWidget);
    expect(find.text('Ledger reference: journal-1', findRichText: true), findsOneWidget);
    expect(find.text('Submitted review revision: version-1', findRichText: true), findsOneWidget);
    expect(find.text('Submitted review revision: version-2', findRichText: true), findsNothing);
    expect(find.text('The existing contribution was recovered. It was not posted again.'), findsOneWidget);
    expect(f.postedKeys, ['saved-receipt']);
    expect(f.postedReviews.single, saved.review!.toJson());
    expect(f.writes, 0);
    await click(tester, 'View in portfolio');
    expect(router.routeInformationProvider.value.uri.path, '/portfolio/$fixtureListingId');
    expect(router.routeInformationProvider.value.uri.queryParameters['versionId'], 'version-1');
    expect(find.text('Contribution: contribution-1', findRichText: true), findsOneWidget);
  });

  testWidgets('B06-25 legacy recovery discloses missing revision and opens portfolio without guessing', (tester) async {
    final f = InvestorFixture()..committed = true
      ..contributionReceiptOverride = {'replayed': true};
    const saved = PendingContribution(amountCents: '5000', key: 'legacy-receipt');
    await f.store.write('account-1', fixtureListingId, saved);
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    await reveal(tester, find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await click(tester, 'Retry same contribution');
    expect(find.text('Contribution confirmed'), findsOneWidget);
    expect(find.text('Original review reference unavailable for this recovered request.'), findsOneWidget);
    expect(find.textContaining('Submitted review revision:'), findsNothing);
    expect(f.postedReviews.single, isNull);
    expect(f.writes, 0);
    await click(tester, 'View in portfolio');
    expect(router.routeInformationProvider.value.uri.path, '/portfolio');
    expect(router.routeInformationProvider.value.uri.queryParameters, isEmpty);
  });
}
