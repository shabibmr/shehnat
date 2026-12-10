import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'google_auth_bloc_test.dart' show FakeGoogleRepository;
import 'participation_fixtures.dart';

class AppGoogleRepository extends FakeGoogleRepository {
  @override
  Future<SessionAccount> signInWithGoogle() async =>
    SessionAccount(accountId:'account-1',credential:'same-token',providerUid:uid);
}
void main(){
  testWidgets('rapid provider transitions retire actual app scope even when UID and token return',(tester)async{
    tester.view.physicalSize=const Size(390,844);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final repo=AppGoogleRepository(),f=InvestorFixture();
    await tester.pumpWidget(ShehnatInvestorApp(sessionRepository:repo,createClient:(_)=>f.client(),pendingStore:f.store));
    await tester.pumpAndSettle();
    final context=tester.element(find.byType(NavigationBar));
    final auth=context.read<AuthBloc>();
    final old=context.read<FinancialScope>();
    final oldApi=context.read<InvestorApi>();
    repo.uid='other';repo.changes.add('other');
    repo.uid='google-user';repo.changes.add(repo.uid);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar),findsNothing);
    expect(old.isClosed,isTrue);
    await expectLater(oldApi.wallet(),throwsA(isA<SessionRevoked>()));
    auth.add(const AuthGoogleRequested());await tester.pumpAndSettle();
    final next=tester.element(find.byType(NavigationBar)).read<FinancialScope>();
    expect(identical(next,old),isFalse);
    expect(next.isClosed,isFalse);
    await tester.pumpWidget(const SizedBox.shrink());await tester.pumpAndSettle();
    await repo.changes.close();
  });
}
