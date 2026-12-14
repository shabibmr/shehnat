import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start, click;

void main() {
  setUp(()=>FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('withdrawal with no eligible bank links to bank management even while requests are disabled',(tester) async {
    final f=InvestorFixture();
    final router=await start(tester,f);
    router.go('/wallet/withdraw');
    await tester.pumpAndSettle();
    expect(find.textContaining('No eligible verified bank account'),findsOneWidget);
    expect(find.text('Withdrawal requests are disabled by the server.'),findsOneWidget);
    await click(tester,'Manage bank accounts');
    expect(router.routeInformationProvider.value.uri.path,'/profile/bank-accounts');
    expect(find.text('No bank accounts added yet.'),findsOneWidget);
    expect(f.bankOptionsReads,greaterThan(0));
    expect(f.ownBankReads,greaterThan(0));
    expect(f.bankUploads,isEmpty);
    expect(f.addedBanks,isEmpty);
    expect(f.writes,0);
  });
}
