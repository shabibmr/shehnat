import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start,review,reveal,click;

void main(){
  testWidgets('exact cents and separate limits; new review is unchecked and read only',(tester)async{
    final fixture=InvestorFixture();
    final router=await start(tester,fixture);
    router.go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    expect(find.text('1 of 3 · Choose your amount'),findsOneWidget);
    final facts=tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact));
    expect(facts.any((w)=>w.label=='Available wallet balance'&&w.cents=='100000'),isTrue);
    expect(facts.any((w)=>w.label=='Remaining funding'&&w.cents=='80000'),isTrue);
    expect(facts.any((w)=>w.label=='Minimum participation'&&w.cents=='1000'),isTrue);
    final amount=find.byType(TextFormField);
    await reveal(tester,amount);
    await tester.enterText(amount,'50.01');
    await click(tester,'Review contribution');
    expect(find.text('2 of 3 · Review your terms'),findsOneWidget);
    final reviewed=tester.widget<InvestorMoneyFact>(find.byKey(const Key('reviewed-contribution-amount')));
    expect(reviewed.cents,'5001');
    expect(find.text('Approved terms reference: version-1',findRichText:true),findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,isFalse);
    expect(fixture.postedKeys,isEmpty);
    expect(fixture.store.entries,isEmpty);
  });

  testWidgets('stale revision clears acknowledgement even when earlier terms reappear',(tester)async{
    final fixture=InvestorFixture();
    final router=await start(tester,fixture);
    await review(tester,router);
    final scope=tester.element(find.byType(Checkbox)).read<FinancialScope>();
    final reader=scope.participation(fixtureListingId);
    fixture.approvedVersion='version-2';
    reader.add(const ReadRequested());
    await tester.pumpAndSettle();
    expect(find.text('Approved terms changed'),findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,isFalse);
    fixture.approvedVersion='version-1';
    reader.add(const ReadRequested());
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,isFalse);
    expect(fixture.postedKeys,isEmpty);
    expect(fixture.store.entries,isEmpty);
  });

  testWidgets('delayed response shows processing only and cannot be confirmed twice',(tester)async{
    final fixture=InvestorFixture()..contributionResponse=Completer<void>();
    final router=await start(tester,fixture);
    await review(tester,router);
    final confirm=find.text('Confirm contribution');
    await reveal(tester,confirm);
    await tester.tap(confirm);
    // Pump bounded frames instead of settling an indeterminate indicator.
    for(var i=0;i<40&&!fixture.contributionCommitted.isCompleted;i++){
      await tester.pump(const Duration(milliseconds:10));
    }
    await tester.pump();
    expect(fixture.postedKeys,hasLength(1));
    expect(fixture.store.entries,hasLength(1));
    expect(find.text('Checking and processing your contribution'),findsOneWidget);
    expect(find.text('Unconfirmed submission'),findsNothing);
    expect(find.text('Confirm contribution'),findsNothing);
    expect(find.text('Retry same contribution'),findsNothing);
    expect(find.text('Contribution confirmed'),findsNothing);
    fixture.contributionResponse!.complete();
    await tester.pumpAndSettle();
    expect(find.text('3 of 3 · Recorded contribution'),findsOneWidget);
    expect(find.text('Contribution confirmed'),findsOneWidget);
    expect(find.text('Ledger reference: journal-1',findRichText:true),findsOneWidget);
    expect(fixture.writes,1);
    expect(fixture.postedKeys,hasLength(1));
    expect(fixture.store.entries,isEmpty);
  });

  testWidgets('saved legacy intent shows its exact amount without substituting current revision',(tester)async{
    final fixture=InvestorFixture(enabled:false)..approvedVersion='version-2';
    const saved=PendingContribution(amountCents:'5001',key:'fixture-legacy');
    await fixture.store.write('account-1',fixtureListingId,saved);
    final router=await start(tester,fixture);
    router.go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    expect(find.text('Resolve the saved request'),findsOneWidget);
    expect(find.byType(TextFormField),findsNothing);
    expect(find.text('Edit amount'),findsNothing);
    final reviewed=tester.widget<InvestorMoneyFact>(find.byKey(const Key('reviewed-contribution-amount')));
    expect(reviewed.cents,'5001');
    expect(find.text('Approved terms reference: version-2',findRichText:true),findsNothing);
    expect(find.text('Recovery cannot proceed until current access, wallet and execution checks pass. The saved request is retained.'),findsOneWidget);
    await reveal(tester,find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await click(tester,'Retry same contribution');
    expect(fixture.postedKeys,isEmpty);
    expect(fixture.store.entries.values.single.key,saved.key);
    expect(fixture.store.entries.values.single.amountCents,saved.amountCents);
  });
}
