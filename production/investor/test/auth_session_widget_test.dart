import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'google_auth_bloc_test.dart' show FakeGoogleRepository;
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'participation_fixtures.dart';

class AppGoogleRepository extends FakeGoogleRepository {
  @override
  Future<SessionAccount> signInWithGoogle() async =>
    SessionAccount(accountId:'account-1',credential:'same-token',providerUid:uid);
}
void main(){
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets('foreground KYC revocation closes an open wallet command route without deleting recovery intent', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = InvestorFixture();
    const pending = PendingContribution(amountCents: '5000', key: 'unconfirmed-contribution');
    await fixture.store.write('account-1', fixtureListingId, pending);
    await tester.pumpWidget(ShehnatInvestorApp(
      sessionRepository: FixtureSessionRepository(initialCredential: 'fixture'),
      createClient: (_) => fixture.client(),
      pendingStore: fixture.store,
    ));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(NavigationBar));
    final access = context.read<AccessBloc>();
    final router = context.read<InvestorRouter>().router;
    expect(access.state.canOpenWalletCommands, isTrue);
    router.go('/wallet/withdraw');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/wallet/withdraw');

    fixture.currentVerification = false;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(access.state.canOpenWalletCommands, isFalse);
    expect(router.routeInformationProvider.value.uri.path, '/kyc/status');
    expect(await fixture.store.read('account-1', fixtureListingId), same(pending));
    expect(fixture.writes, 0);

    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/kyc/status');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('foreground permission refresh is bounded and pauses while inactive', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = InvestorFixture();
    await tester.pumpWidget(ShehnatInvestorApp(
      sessionRepository: FixtureSessionRepository(initialCredential: 'fixture'),
      createClient: (_) => fixture.client(),
      pendingStore: fixture.store,
    ));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    final access = tester.element(find.byType(NavigationBar)).read<AccessBloc>();
    expect(access.state.canInvest, isTrue);

    fixture.investmentPermission = false;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(access.state.canInvest, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    fixture.investmentPermission = true;
    await tester.pump(const Duration(minutes: 2));
    expect(access.state.canInvest, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(access.state.canInvest, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('resuming the actual app revalidates revoked permission and KYC', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = InvestorFixture();
    await tester.pumpWidget(ShehnatInvestorApp(
      sessionRepository: FixtureSessionRepository(initialCredential: 'fixture'),
      createClient: (_) => fixture.client(),
      pendingStore: fixture.store,
    ));
    await tester.pumpAndSettle();
    final access = tester.element(find.byType(NavigationBar)).read<AccessBloc>();
    expect(access.state.canInvest, isTrue);
    expect(access.state.canOpenWalletCommands, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    fixture.investmentPermission = false;
    fixture.currentVerification = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(access.state.canInvest, isFalse);
    expect(access.state.canOpenWalletCommands, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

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
