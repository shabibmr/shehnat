import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

void main(){
  testWidgets('eligible banks are masked and default is read-only even when withdrawals are disabled',(tester) async{
    final f=InvestorFixture()
      ..bankOptions=[{'id':'bank-1','bank_name':'Fixture Bank','account_last_four':'1234','version':1,'is_default':true}]
      ..bankOptionsHasMore=true
      ..moreBankOptions=[{'id':'bank-2','bank_name':'Later Bank','account_last_four':'5678','version':2,'is_default':false}];
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-WAL-04')),findsOneWidget);
    expect(find.text('Fixture Bank'),findsOneWidget);
    expect(find.text('•••• 1234'),findsOneWidget);
    expect(find.text('Default'),findsOneWidget);
    final more=find.text('Load more verified banks');
    await tester.ensureVisible(more);await tester.tap(more);await tester.pumpAndSettle();
    expect(find.text('Later Bank'),findsOneWidget);
    expect(find.text('Fixture Bank'),findsOneWidget);
    expect(find.text('Load more verified banks'),findsNothing);
    expect(find.byType(TextField),findsNothing);
    expect(f.writes,0);
  });
  testWidgets('failed refresh clears previously displayed banks',(tester) async{
    final f=InvestorFixture()
      ..bankOptions=[{'id':'bank-1','bank_name':'Fixture Bank','account_last_four':'1234','version':1,'is_default':false}];
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.text('Fixture Bank'),findsOneWidget);
    f.bankOptionsFailure=true;
    final refresh=find.text('Refresh bank accounts');
    await tester.ensureVisible(refresh);await tester.tap(refresh);await tester.pumpAndSettle();
    expect(find.text('Fixture Bank'),findsNothing);
    expect(find.textContaining('Unable to load verified bank accounts'),findsOneWidget);
  });
  testWidgets('pending investor cannot deep link to eligible bank list',(tester) async{
    final f=InvestorFixture(verified:false);
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-WAL-04')),findsNothing);
    expect(f.bankOptionsReads,0);
  });
}
