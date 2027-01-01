import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

Future<void> revealInScreen(WidgetTester tester, String screenKey, Finder target) async {
  final list=find.descendant(of:find.byKey(Key(screenKey)),matching:find.byType(ListView));
  for(var i=0;i<20&&target.hitTestable().evaluate().isEmpty;i++){
    await tester.drag(list,const Offset(0,-200));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(),findsOneWidget);
}
Future<void> revealProfile(WidgetTester tester,Finder target) =>
  revealInScreen(tester,'screen-PROF-01',target);
Future<void> revealDetails(WidgetTester tester,Finder target) =>
  revealInScreen(tester,'screen-PROF-06',target);
Future<void> openDetails(WidgetTester tester) async {
  final row=find.text('Personal details');
  await revealProfile(tester,row);await tester.tap(row);await tester.pumpAndSettle();
  expect(find.byKey(const Key('screen-PROF-06')),findsOneWidget);
}
Future<void> startEditingDisplayName(WidgetTester tester) async {
  final edit=find.byKey(const Key('edit-display-name'));
  await revealDetails(tester,edit);await tester.tap(edit);await tester.pumpAndSettle();
}
void main(){
  testWidgets('profile only edits display name via edit icon and resolves identity country names',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    await openDetails(tester);
    expect(find.byType(TextField),findsNothing);
    await startEditingDisplayName(tester);
    final field=find.byKey(const Key('profile-display-name'));
    await revealDetails(tester,field);
    expect(find.byType(TextField),findsOneWidget);
    await tester.enterText(field,'New display name');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(f.profilePatches,[{'displayName':'New display name','version':1}]);
    expect(f.profileName,'New display name');
    expect(find.text('Display name updated.'),findsOneWidget);
    expect(find.byType(TextField),findsNothing);
    expect(find.text('New display name'),findsOneWidget);
    for(final (label,value) in [
      ('Nationality','India'),
      ('Country of residence','United Arab Emirates'),
      ('Account status','Active'),
      ('KYC status','Approved'),
      ('Account type','Customer'),
      ('Equity access','Not eligible'),
    ]){
      await revealDetails(tester,find.text(value));
      expect(find.ancestor(of:find.text(value),matching:find.byType(MergeSemantics)),findsWidgets);
      expect(find.text(label),findsOneWidget);
    }
    expect(find.text('Not provided'),findsNothing);
    expect(find.text(const InvestorStrings().verifiedIdentityFieldsAreRead),findsNothing);
    final help=find.byTooltip(const InvestorStrings().aboutVerifiedDetails);
    await tester.ensureVisible(help);await tester.pumpAndSettle();
    await tester.tap(help);await tester.pumpAndSettle();
    expect(find.text(const InvestorStrings().verifiedIdentityFieldsAreRead),findsOneWidget);
    expect(find.byType(TextField),findsNothing);
  });
  testWidgets('cancel restores display name without saving',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    await openDetails(tester);
    await startEditingDisplayName(tester);
    final field=find.byKey(const Key('profile-display-name'));
    await tester.enterText(field,'Discarded name');
    await tester.tap(find.byKey(const Key('cancel-display-name')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField),findsNothing);
    expect(find.text('Discarded name'),findsNothing);
    expect(find.text('Amina'),findsWidgets);
    expect(f.profilePatches,isEmpty);
  });
  testWidgets('stale version prevents another save until explicit refresh',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    await openDetails(tester);
    await startEditingDisplayName(tester);
    await revealDetails(tester,find.byKey(const Key('profile-display-name')));
    f.profileConflict=true;
    await tester.enterText(find.byKey(const Key('profile-display-name')),'Changed');
    await tester.testTextInput.receiveAction(TextInputAction.done);await tester.pumpAndSettle();
    expect(f.profilePatches.length,1);
    expect(find.byKey(const Key('profile-display-name')),findsNothing);
    expect(find.byKey(const Key('profile-message')),findsOneWidget);
    f.profileConflict=false;
    final refresh=find.text(const InvestorStrings().retry);
    await revealDetails(tester,refresh);await tester.tap(refresh);await tester.pumpAndSettle();
    await startEditingDisplayName(tester);
    await revealDetails(tester,find.byKey(const Key('profile-display-name')));
    expect(tester.widget<TextField>(find.byKey(const Key('profile-display-name'))).controller!.text,'Amina');
  });
  testWidgets('missing profile permission hides editing',(tester) async{
    final f=InvestorFixture()..profilePermission=false;
    final router=await start(tester,f);
    router.go('/profile/details');await tester.pumpAndSettle();
    expect(find.byKey(const Key('edit-display-name')),findsNothing);
    expect(find.byKey(const Key('profile-display-name')),findsNothing);
    expect(f.profilePatches,isEmpty);
  });
  testWidgets('replacement session never retains previous profile draft',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    await openDetails(tester);
    await startEditingDisplayName(tester);
    final field=find.byKey(const Key('profile-display-name'));
    await revealDetails(tester,field);
    final auth=BlocProvider.of<AuthBloc>(tester.element(field));
    await tester.enterText(field,'Unsaved previous session');
    auth.add(const AuthSignOutRequested());await tester.pumpAndSettle();
    f.profileName='Next session';
    auth.add(const AuthCredentialSubmitted('next'));await tester.pumpAndSettle();
    router.go('/profile/details');await tester.pumpAndSettle();
    await startEditingDisplayName(tester);
    await revealDetails(tester,find.byKey(const Key('profile-display-name')));
    expect(tester.widget<TextField>(find.byKey(const Key('profile-display-name'))).controller!.text,'Next session');
    expect(f.profilePatches,isEmpty);
  });
  testWidgets('every account row opens its destination',(tester) async{
    const copy=InvestorStrings();
    for(final (label,screen) in [
      (copy.personalDetails,'PROF-06'),
      (copy.bankAccounts,'WAL-04'),(copy.myDocuments,'PROF-DOCS'),(copy.kycDocuments,'REG-04'),
      ('Identity verification: Approved','REG-12'),('Activity','PROF-04'),
      ('Settings','PROF-05'),
      (copy.accountStatement,'PROF-07'),
      (copy.myTrades,'PROF-08'),
      (copy.gainsAndLossesReport,'PROF-09'),
      (copy.profitAndLossStatement,'PROF-10'),
    ]){
      final router=await start(tester,InvestorFixture()..equityEligible=true);
      router.go('/profile');await tester.pumpAndSettle();
      final target=find.text(label);
      await revealProfile(tester,target);await tester.tap(target);await tester.pumpAndSettle();
      expect(find.byKey(Key('screen-$screen')),findsOneWidget,reason:label);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    final router=await start(tester,InvestorFixture()..equityEligible=true);
    router.go('/profile');await tester.pumpAndSettle();
    expect(find.text('Equity'),findsNothing);
    final notifications=find.text(copy.notifications);
    await revealProfile(tester,notifications);await tester.tap(notifications);await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path,'/profile');
    expect(find.byKey(const Key('screen-PROF-01')).hitTestable(),findsNothing);
  });
  testWidgets('an unverified investor sees no bank accounts row',(tester) async{
    final router=await start(tester,InvestorFixture(verified:false));
    router.go('/profile');await tester.pumpAndSettle();
    expect(find.text(const InvestorStrings().bankAccounts),findsNothing);
  });
  testWidgets('an empty display name is refused before any request',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    await openDetails(tester);
    await startEditingDisplayName(tester);
    final field=find.byKey(const Key('profile-display-name'));
    await revealDetails(tester,field);
    await tester.enterText(field,'   ');
    await tester.testTextInput.receiveAction(TextInputAction.done);await tester.pumpAndSettle();
    final save=find.text('Save');
    await revealDetails(tester,save);await tester.tap(save);await tester.pumpAndSettle();
    expect(f.profilePatches,isEmpty);
    expect(find.text(const InvestorStrings().enterADisplayNameOf),findsOneWidget);
  });
  testWidgets('the account page keeps its appearance when the device is dark',(tester) async{
    final router=await start(tester,InvestorFixture());
    router.go('/profile');await tester.pumpAndSettle();
    final page=find.byKey(const Key('screen-PROF-01'));
    final before=Theme.of(tester.element(page)).colorScheme;
    tester.platformDispatcher.platformBrightnessTestValue=Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(page)).colorScheme,before);
    expect(tester.takeException(),isNull);
  });
  testWidgets('sign out leaves the account and its data',(tester) async{
    final router=await start(tester,InvestorFixture());
    router.go('/profile');await tester.pumpAndSettle();
    final out=find.text('Sign out');
    await revealProfile(tester,out);await tester.tap(out);await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path,'/welcome');
    expect(find.text('Amina'),findsNothing);
    router.go('/profile');await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path,'/welcome');
  });
}
