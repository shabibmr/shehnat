import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

Future<void> revealProfile(WidgetTester tester,Finder target) async {
  final list=find.descendant(of:find.byKey(const Key('screen-PROF-01')),matching:find.byType(ListView));
  for(var i=0;i<20&&target.hitTestable().evaluate().isEmpty;i++){
    await tester.drag(list,const Offset(0,-200));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(),findsOneWidget);
}
void main(){
  testWidgets('profile only edits display name and resolves identity country names',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    final field=find.byKey(const Key('profile-display-name'));
    await revealProfile(tester,field);
    expect(find.byType(TextField),findsOneWidget);
    await tester.enterText(field,'New display name');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final save=find.text('Save display name');
    await revealProfile(tester,save);await tester.tap(save);await tester.pumpAndSettle();
    expect(f.profilePatches,[{'displayName':'New display name','version':1}]);
    expect(f.profileName,'New display name');
    expect(find.text('Display name updated.'),findsOneWidget);
    final details = find.byType(ShehnatDetailSection);
    final section = tester.widget<ShehnatDetailSection>(details);
    expect(section.items.where((item) => item.label == 'Nationality' && item.value == 'India'), hasLength(1));
    expect(section.items.where((item) => item.label == 'Country of residence' && item.value == 'United Arab Emirates'), hasLength(1));
    await revealProfile(tester,find.descendant(of: details, matching: find.text('India')));
    await revealProfile(tester,find.descendant(of: details, matching: find.text('United Arab Emirates')));
    expect(find.byType(TextField).evaluate().length,lessThanOrEqualTo(1));
  });
  testWidgets('stale version prevents another save until explicit refresh',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    await revealProfile(tester,find.byKey(const Key('profile-display-name')));
    f.profileConflict=true;
    await tester.enterText(find.byKey(const Key('profile-display-name')),'Changed');
    await tester.testTextInput.receiveAction(TextInputAction.done);await tester.pumpAndSettle();
    final save=find.text('Save display name');
    await revealProfile(tester,save);await tester.tap(save);await tester.pumpAndSettle();
    expect(f.profilePatches.length,1);
    expect(find.byKey(const Key('profile-display-name')),findsNothing);
    expect(find.byKey(const Key('profile-message')),findsOneWidget);
    f.profileConflict=false;
    final refresh=find.text('Refresh personal details');
    await revealProfile(tester,refresh);await tester.tap(refresh);await tester.pumpAndSettle();
    await revealProfile(tester,find.byKey(const Key('profile-display-name')));
    expect(tester.widget<TextField>(find.byKey(const Key('profile-display-name'))).controller!.text,'Amina');
  });
  testWidgets('missing profile permission hides editing',(tester) async{
    final f=InvestorFixture()..profilePermission=false;
    final router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-display-name')),findsNothing);
    expect(f.profilePatches,isEmpty);
  });
  testWidgets('replacement session never retains previous profile draft',(tester) async{
    final f=InvestorFixture(),router=await start(tester,f);
    router.go('/profile');await tester.pumpAndSettle();
    final field=find.byKey(const Key('profile-display-name'));
    await revealProfile(tester,field);
    final auth=BlocProvider.of<AuthBloc>(tester.element(field));
    await tester.enterText(field,'Unsaved previous session');
    auth.add(const AuthSignOutRequested());await tester.pumpAndSettle();
    f.profileName='Next session';
    auth.add(const AuthCredentialSubmitted('next'));await tester.pumpAndSettle();
    router.go('/profile');await tester.pumpAndSettle();
    await revealProfile(tester,field);
    expect(tester.widget<TextField>(field).controller!.text,'Next session');
    expect(f.profilePatches,isEmpty);
  });
}
