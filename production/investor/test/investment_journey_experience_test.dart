import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/portfolio/presentation/recorded_investment_journey.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';

ShipmentMilestone record(int stage) => ShipmentMilestone.fromJson({
  'stage': stage, 'recordedAt': '2026-12-01T00:00:00Z',
});
final snapshot = List.filled(64, 'a').join();
PostedReturnsSummary summary() => PostedReturnsSummary.fromJson({
  'snapshot': snapshot, 'allocationCount': '1', 'capitalCents': '101',
  'profitLossCents': '-101', 'payoutCents': '0',
});
PostedReturns history(String token) => PostedReturns.fromJson({
  'snapshot': token, 'hasMore': false, 'items': [{
    'allocation_id': 'allocation-1', 'listing_id': 'listing-1',
    'listing_version_id': 'historical-v1', 'contribution_id': 'contribution-1',
    'capital_cents': '101', 'profit_loss_cents': '-101',
    'payout_cents': '0', 'posted_at': '2026-12-01T00:00:00Z',
  }],
});
Widget host(Widget child) => MaterialApp(home: Scaffold(
  body: SingleChildScrollView(child: child),
));

void main() {
  testWidgets('journey illustrates recorded milestones only, including unknown stage',
      (tester) async {
    await tester.pumpWidget(host(RecordedInvestmentJourney(
      milestones: [record(2), record(5), record(99)],
    )));
    expect(find.byType(InvestorDimensionArt), findsNWidgets(3));
    expect(find.text('Loaded'), findsOneWidget);
    expect(find.text('Goods sold'), findsOneWidget);
    expect(find.text('Goods purchased'), findsNothing);
    expect(find.text('Stage 99 recorded 2026-12-01T00:00:00Z'), findsOneWidget);
    expect(find.textContaining('Settlement paid'), findsNothing);
  });

  testWidgets('empty journey shows no invented milestones', (tester) async {
    await tester.pumpWidget(host(const RecordedInvestmentJourney(milestones: [])));
    expect(find.byType(InvestorDimensionArt), findsNothing);
    expect(find.text('No milestones recorded for this shipment.'), findsOneWidget);
  });

  testWidgets('posted loss and historical identity remain visible; drift hides history',
      (tester) async {
    await tester.pumpWidget(host(PostedSettlementView(
      summary: summary(), returns: history(snapshot), showHistory: true,
    )));
    expect(find.text('Profit / loss · -\$1.01'), findsOneWidget);
    expect(find.text('Holding revision: historical-v1'), findsOneWidget);
    expect(find.text('Recorded payout · \$0.00'), findsNWidgets(2));
    await tester.pumpWidget(host(PostedSettlementView(
      summary: summary(), returns: history(List.filled(64, 'b').join()),
      showHistory: true,
    )));
    expect(find.text('Holding revision: historical-v1'), findsNothing);
    expect(find.text('Profit / loss · -\$1.01'), findsNothing);
    expect(find.text('Posted profit / loss · -\$1.01'), findsOneWidget);
  });
}
