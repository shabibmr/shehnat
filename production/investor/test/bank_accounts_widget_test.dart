import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/withdrawal/data/bank_account_data.dart';
import 'package:shehnat_investor/features/withdrawal/presentation/bank_accounts_cubit.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show reveal, start;

Map<String,dynamic> bank(String id,String name,String last,String status,[String? reason])=>{
  'id':id,'bankName':name,'bankCountryId':'IN','accountHolderName':'Amina','swiftCode':'ABCDINAA',
  'lastFour':last,'status':status,'version':1,'decisionReason':reason,'submittedAt':'2026-12-14T00:00:00Z',
};

final request=NewBankAccount(countryId:'country-1',bankName:' Fixture Bank ',holderName:'Amina',
  iban:'AE070331234567890123456',accountNumber:'',swiftCode:'ABCDAEAA',proofName:'statement.PDF',
  proofBytes:Uint8List.fromList([37,80,68,70]));

Future<void> press(WidgetTester tester,Finder target) async {
  if(target.evaluate().isEmpty)await reveal(tester,target);
  await tester.ensureVisible(target);await tester.pumpAndSettle();
  await tester.tap(target);await tester.pumpAndSettle();
}

void expectBankMetrics(WidgetTester tester, String suffix, String status, {String? branch}) {
  final matches = tester.widgetList<ShehnatMetricGroup>(find.byType(ShehnatMetricGroup)).where((group) =>
      group.items.any((item) => item.label == 'Account ending' && item.value == suffix));
  expect(matches, hasLength(1));
  final items = matches.single.items;
  expect(items.any((item) => item.label == 'Verification status' && item.value == status), isTrue);
  if (branch != null) {
    expect(items.any((item) => item.label == 'Bank branch' && item.value == branch), isTrue);
  }
}

void main(){
  testWidgets('own accounts show status, masked number and removal',(tester) async{
    final f=InvestorFixture()
      ..ownBanks=[bank('bank-1','Fixture Bank','1234','verified')]
      ..moreOwnBanks=[bank('bank-2','Later Bank','5678','rejected','Name does not match')];
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-WAL-04')),findsOneWidget);
    expectBankMetrics(tester, '•••• 1234', 'Verified');
    final more=find.text('Load more accounts');
    await press(tester,more);
    expectBankMetrics(tester, '•••• 5678', 'Rejected');
    expect(find.text('Name does not match'), findsOneWidget);
    expect(find.text('Fixture Bank'),findsOneWidget);
    expect(find.textContaining('A rejected account requires a new submission'),findsOneWidget);
    final remove=find.byTooltip('Remove Fixture Bank');
    await press(tester,remove);
    expect(f.removedBanks,isEmpty);
    await tester.tap(find.widgetWithText(FilledButton,'Remove'));await tester.pumpAndSettle();
    expect(f.removedBanks,['/api/v1/me/bank-accounts/bank-1/remove']);
    await tester.drag(find.byType(ListView).last,const Offset(0,2000));await tester.pumpAndSettle();
    expect(find.text('Account removed.'),findsOneWidget);
  });

  testWidgets('an incomplete form sends nothing',(tester) async{
    final f=InvestorFixture();
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    await press(tester,find.text('Add Bank'));
    await press(tester,find.text('Submit for verification'));
    expect(find.textContaining('Fill in the country'),findsOneWidget);
    expect(f.bankUploads,isEmpty);
    expect(f.addedBanks,isEmpty);
  });

  testWidgets('Add Bank opens the form and Cancel closes it',(tester) async{
    final f=InvestorFixture();
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.text('Submit for verification'),findsNothing);
    await press(tester,find.text('Add Bank'));
    expect(find.byType(Dialog),findsOneWidget);
    await press(tester,find.text('Cancel'));
    expect(find.byType(Dialog),findsNothing);
    expect(find.byKey(const Key('screen-WAL-04')),findsOneWidget);
  });

  testWidgets('failed refresh clears previously displayed accounts',(tester) async{
    final f=InvestorFixture()..ownBanks=[bank('bank-1','Fixture Bank','1234','pending')];
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.text('Fixture Bank'),findsOneWidget);
    f.ownBanksFailure=true;
    final refresh=find.text('Refresh bank accounts');
    await press(tester,refresh);
    expect(find.text('Fixture Bank'),findsNothing);
    expect(find.textContaining('Unable to load bank accounts'),findsOneWidget);
  });

  testWidgets('pending investor cannot deep link to bank accounts',(tester) async{
    final f=InvestorFixture(verified:false);
    final router=await start(tester,f);
    router.go('/profile/bank-accounts');await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-WAL-04')),findsNothing);
    expect(f.ownBankReads,0);
  });

  testWidgets('approved investor can continue from KYC status to bank setup',(tester) async {
    final f=InvestorFixture()
      ..ownBanks=[{...bank('bank-1','Fixture Bank','1234','verified'),'bankBranch':'Main branch'}];
    final router=await start(tester,f);
    router.go('/kyc/status');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-REG-12')),findsOneWidget);
    await press(tester,find.text('Set up verified bank accounts'));
    expect(find.byKey(const Key('screen-WAL-04')),findsOneWidget);
    expectBankMetrics(tester, '•••• 1234', 'Verified', branch: 'Main branch');
    expect(f.ownBankReads,greaterThan(0));
  });

  testWidgets('pending KYC status does not offer bank setup',(tester) async {
    final f=InvestorFixture(verified:false);
    final router=await start(tester,f);
    router.go('/kyc/status');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-REG-12')),findsOneWidget);
    expect(find.text('Set up verified bank accounts'),findsNothing);
    expect(f.ownBankReads,0);
  });

  test('branch metadata is optional and trimmed before submission',(){
    final withBranch=NewBankAccount(countryId:request.countryId,bankName:request.bankName,
      holderName:request.holderName,bankBranch:' Main branch ',iban:request.iban,
      accountNumber:request.accountNumber,swiftCode:request.swiftCode,proofName:request.proofName,
      proofBytes:request.proofBytes);
    expect(withBranch.body('proof')['bankBranch'],'Main branch');
    expect(request.body('proof').containsKey('bankBranch'),isFalse);
    expect(OwnBankAccount.fromJson({...bank('bank-1','Bank','1234','pending'),
      'bankBranch':'Main branch'}).bankBranch,'Main branch');
    expect(OwnBankAccount.fromJson(bank('bank-1','Bank','1234','pending')).bankBranch,isNull);
  });

  test('explains a server-rejected IBAN jurisdiction without reporting success',() async {
    final f=InvestorFixture()..addBankError='iban_country_mismatch';
    final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
    await cubit.load();
    expect(await cubit.add(request),isFalse);
    expect(cubit.state.message,'The IBAN country does not match the selected bank country.');
    await cubit.close();
  });

  group('submitting an account',(){
    test('uploads the proof first, then sends the account that uses it',() async{
      final f=InvestorFixture();
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      expect(await cubit.add(request),isTrue);
      expect(f.bankUploads.single['documentType'],'bank_proof');
      expect(f.bankUploads.single['mimeType'],'application/pdf');
      expect(f.addedBanks.single,{
        'bankCountryId':'country-1','bankName':'Fixture Bank','accountHolderName':'Amina',
        'iban':'AE070331234567890123456','swiftCode':'ABCDAEAA','proofDocumentVersionId':'proof-version-1',
      });
      expect(cubit.state.message,startsWith('Account submitted'));
      await cubit.close();
    });
    test('explains a duplicate and reports no success',() async{
      final f=InvestorFixture()..addBankError='bank_account_exists';
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      expect(await cubit.add(request),isFalse);
      expect(cubit.state.message,'This account is already on your list.');
      await cubit.close();
    });
    test('refresh and duplicate submission cannot overtake an in-flight proof upload',() async{
      final f=InvestorFixture()..bankUploadResponse=Completer<void>();
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      final pending=cubit.add(request);
      await f.bankUploadArrived.future;
      final reads=f.ownBankReads;
      await cubit.load();
      expect(f.ownBankReads,reads);
      expect(await cubit.add(request),isFalse);
      expect(f.bankUploads.length,1);
      f.bankUploadResponse!.complete();
      expect(await pending,isTrue);
      expect(f.addedBanks.length,1);
      await cubit.close();
    });
    test('revocation during proof upload prevents account command',() async{
      final f=InvestorFixture()..bankUploadResponse=Completer<void>();
      var current=true;
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>current);
      await cubit.load();
      final pending=cubit.add(request);
      await f.bankUploadArrived.future;
      current=false;
      f.bankUploadResponse!.complete();
      expect(await pending,isFalse);
      expect(f.addedBanks,isEmpty);
      expect(cubit.state.accounts,isEmpty);
      await cubit.close();
    });
    test('rejects missing bank and holder names before uploading proof',() async{
      final f=InvestorFixture();
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      final invalid=NewBankAccount(countryId:request.countryId,bankName:' ',holderName:request.holderName,
        iban:request.iban,accountNumber:request.accountNumber,swiftCode:request.swiftCode,
        proofName:request.proofName,proofBytes:request.proofBytes);
      expect(await cubit.add(invalid),isFalse);
      expect(cubit.state.message,contains('bank and account holder names'));
      expect(f.bankUploads,isEmpty);
      expect(f.addedBanks,isEmpty);
      await cubit.close();
    });
    test('rejects a checksum-valid national IBAN mismatch before proof upload',() async{
      final f=InvestorFixture();
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      // Same vector as bank-accounts.test.mjs: mod-97 passes, AE length does not.
      final invalid=NewBankAccount(countryId:request.countryId,bankName:request.bankName,
        holderName:request.holderName,iban:'AE70123456789012345678',
        accountNumber:'',swiftCode:request.swiftCode,proofName:request.proofName,
        proofBytes:request.proofBytes);
      expect(await cubit.add(invalid),isFalse);
      expect(cubit.state.message,contains('IBAN is not valid'));
      expect(f.bankUploads,isEmpty);
      expect(f.addedBanks,isEmpty);
      await cubit.close();
    });
    test('rejects invalid bank details before proof upload',() async{
      final f=InvestorFixture();
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      final invalid=NewBankAccount(countryId:request.countryId,bankName:request.bankName,
        holderName:request.holderName,iban:'AE000000000000000000000',
        accountNumber:'',swiftCode:request.swiftCode,proofName:request.proofName,
        proofBytes:request.proofBytes);
      expect(await cubit.add(invalid),isFalse);
      expect(cubit.state.message,contains('IBAN is not valid'));
      expect(f.bankUploads,isEmpty);
      expect(f.addedBanks,isEmpty);
      await cubit.close();
    });
    test('rejects unsupported proof before upload',() async{
      final f=InvestorFixture();
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      final invalid=NewBankAccount(countryId:request.countryId,bankName:request.bankName,
        holderName:request.holderName,iban:request.iban,accountNumber:request.accountNumber,
        swiftCode:request.swiftCode,proofName:'statement.exe',proofBytes:request.proofBytes);
      expect(await cubit.add(invalid),isFalse);
      expect(f.bankUploads,isEmpty);
      expect(f.addedBanks,isEmpty);
      await cubit.close();
    });
    test('contradictory submission receipt is not reported as success',() async{
      final f=InvestorFixture()..badBankReceipt=true;
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      expect(await cubit.add(request),isFalse);
      expect(cubit.state.message,contains('not confirmed'));
      expect(cubit.state.submissionUnconfirmed,isTrue);
      expect(await cubit.add(request),isFalse);
      expect(f.bankUploads.length,1);
      f.ownBanksFailure=true;
      await cubit.load();
      expect(cubit.state.submissionUnconfirmed,isTrue);
      expect(await cubit.add(request),isFalse);
      f.ownBanksFailure=false;
      await cubit.load();
      expect(cubit.state.submissionUnconfirmed,isFalse);
      expect(cubit.state.message,contains('Review the list'));
      expect(f.bankUploads.length,1);
      await cubit.close();
    });
    test('duplicate continuation invalidates bank projection and requires refresh',() async{
      final f=InvestorFixture()..ownBanks=[bank('bank-1','Fixture Bank','1234','pending')]
        ..moreOwnBanks=[bank('bank-1','Fixture Bank','1234','pending')];
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      await cubit.more();
      expect(cubit.state.loadFailed,isTrue);
      expect(cubit.state.accounts,isEmpty);
      await cubit.close();
    });
    test('default preference is sent only for a verified account that is not already preferred',() async{
      final f=InvestorFixture()..ownBanks=[
        {...bank('bank-1','Fixture Bank','1234','verified'),'isDefault':false},
        {...bank('bank-2','Other Bank','5678','pending'),'isDefault':false},
        {...bank('bank-3','Home Bank','9012','verified'),'isDefault':true},
      ];
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>true);
      await cubit.load();
      final accounts=cubit.state.accounts;
      await cubit.setDefault(accounts[1]);
      await cubit.setDefault(accounts[2]);
      expect(f.defaultBanks,isEmpty);
      await cubit.setDefault(accounts[0]);
      expect(f.defaultBanks,[{'version':1}]);
      expect(cubit.state.message,'Default bank preference updated.');
      expect(f.addedBanks,isEmpty);
      expect(f.removedBanks,isEmpty);
      await cubit.close();
    });
    test('sends nothing once access has changed',() async{
      final f=InvestorFixture();
      var current=true;
      final cubit=BankAccountsCubit(InvestorApi(f.client()),isCurrent:()=>current);
      await cubit.load();
      current=false;
      expect(await cubit.add(request),isFalse);
      expect(f.bankUploads,isEmpty);
      await cubit.close();
    });
  });
}
