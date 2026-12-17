import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_identity.dart';
import 'package:shehnat_deal_broker/features/access/domain/account_access.dart';
import 'package:shehnat_deal_broker/features/access/domain/account_session.dart';
import 'package:shehnat_deal_broker/features/access/presentation/account_entry_panel.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/account_entry_bloc.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/account_entry_event.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/account_entry_state.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/role_selection_bloc.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/role_selection_event.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/role_selection_state.dart';
import 'package:shehnat_deal_broker/features/access/presentation/role_selection_page.dart';
import 'support/fake_identity.dart';

final class FakeActions implements AccountSessionActions {
  SignInOutcome outcome = SignInOutcome.signedIn;
  Object? error;
  final created = <List<String>>[];
  var roleSelections = 0;
  @override
  Future<SignInOutcome> signInWithGoogle() async { if (error case final Object e) throw e; return outcome; }
  @override
  Future<void> createAccount(String firstName, String displayName) async {
    if (error case final Object e) throw e;
    created.add([firstName, displayName]);
  }
  @override
  Future<void> selectDealBrokerRole() async { if (error case final Object e) throw e; roleSelections++; }
}

Map<String, dynamic> account({String type = 'customer', List<String> permissions = const ['listing.create']}) =>
    {'id': 'u1', 'accountType': type, 'partyId': 'p1', 'permissions': permissions};
Map<String, dynamic> party({String status = 'active', String kyc = 'approved', String id = 'p1'}) =>
    {'id': id, 'status': status, 'kyc_status': kyc};
Map<String, dynamic> manager(String? role) =>
    {'role': role, 'profile': role == 'active' ? {'trading_name': 'T'} : null};

void main() {
  group('account and role policy', () {
    AccountAccess decide({Map<String, dynamic>? a, Map<String, dynamic>? p, String? role = 'active', List<Object?>? apps}) =>
        decideAccountAccess(AccountFacts(account: a ?? account(), party: p ?? party(),
            managerProfile: manager(role), applications: apps));

    test('active broker role with approved KYC and permission is approved', () {
      expect(decide(), AccountAccess.approved);
    });
    test('shared party with investor access but no broker role must choose a role', () {
      expect(decide(role: null, a: account(permissions: ['profile.own', 'investment.create']), apps: const []),
          AccountAccess.roleSelection);
    });
    test('approved KYC never grants broker permissions by itself', () {
      expect(decide(role: 'active', a: account(permissions: ['profile.own'])), AccountAccess.onboarding);
      expect(decide(role: null, apps: const []), AccountAccess.roleSelection);
    });
    test('existing broker registration resumes onboarding instead of role choice', () {
      expect(decide(role: null, apps: [{'application_type': 'manager_registration', 'status': 'draft'}]),
          AccountAccess.onboarding);
      expect(decide(role: null, apps: [{'application_type': 'manager_registration', 'status': 'withdrawn'}]),
          AccountAccess.roleSelection);
    });
    test('pending or rejected roles stay in onboarding', () {
      expect(decide(role: 'pending'), AccountAccess.onboarding);
      expect(decide(role: 'rejected'), AccountAccess.onboarding);
    });
    test('suspension gates block the workspace', () {
      expect(decide(role: 'suspended'), AccountAccess.suspended);
      expect(decide(p: party(status: 'suspended')), AccountAccess.suspended);
    });
    test('revoked, unknown, staff and mismatched party deny by default', () {
      expect(decide(role: 'revoked'), AccountAccess.locked);
      expect(decide(role: 'superuser'), AccountAccess.locked);
      expect(decide(a: account(type: 'staff')), AccountAccess.locked);
      expect(decide(p: party(id: 'other')), AccountAccess.locked);
      expect(decide(p: party(status: 'closed')), AccountAccess.locked);
      expect(decide(role: null, apps: null), AccountAccess.locked);
    });
    test('account name rules match the register contract', () {
      expect(validateAccountName(' Amina ', 'Amina T'), isNull);
      expect(validateAccountName('  ', 'x'), AccountNameError.firstNameRequired);
      expect(validateAccountName('a' * 101, 'x'), AccountNameError.firstNameTooLong);
      expect(validateAccountName('a', ''), AccountNameError.displayNameRequired);
      expect(validateAccountName('a', 'b' * 201), AccountNameError.displayNameTooLong);
    });
  });

  group('identity account creation and role choice', () {
    late FakeGateway gateway;
    late AccountServer server;
    late BrokerIdentity identity;
    Future<void> boot() async {
      identity = BrokerIdentity(gateway, 'https://example.test', markers: MemoryMarkers(), httpClient: server.client);
      addTearDown(identity.dispose);
      await identity.start();
      gateway.emit('uid-a');
      await pumpEventQueue();
    }
    setUp(() { gateway = FakeGateway(); });

    test('new verified identity creates one shared account then chooses a role', () async {
      server = AccountServer(registered: false, role: null, kyc: 'not_submitted');
      await boot();
      expect(identity.state, BrokerIdentityState.registrationRequired);
      await identity.createAccount(' Amina ', ' Amina T ');
      expect(server.registerCalls, 1);
      expect(identity.state, BrokerIdentityState.roleSelection);
      await identity.selectDealBrokerRole();
      expect(identity.state, BrokerIdentityState.onboarding);
    });

    test('lost registration response is recovered without a second account', () async {
      server = AccountServer(registered: false, role: null, kyc: 'not_submitted')..registerStatus = 409;
      await boot();
      await identity.createAccount('Amina', 'Amina T');
      expect(identity.state, BrokerIdentityState.roleSelection);
      expect(server.registerCalls, 1);
      expect(server.requests.where((r) => r.endsWith('/auth/register')), hasLength(1));
    });

    test('already registered identity is never registered again', () async {
      server = AccountServer(registered: false, role: null, kyc: 'not_submitted');
      await boot();
      server.registered = true; // another device finished registration
      await identity.createAccount('Amina', 'Amina T');
      expect(server.registerCalls, 0);
      expect(identity.state, BrokerIdentityState.roleSelection);
    });

    test('invalid names are rejected before any request', () async {
      server = AccountServer(registered: false, role: null);
      await boot();
      final before = server.requests.length;
      await expectLater(identity.createAccount('', 'x'), throwsFormatException);
      expect(server.requests.length, before);
    });

    test('role choice is per identity generation and survives a refresh', () async {
      server = AccountServer(role: null, kyc: 'approved');
      await boot();
      expect(identity.state, BrokerIdentityState.roleSelection);
      await identity.selectDealBrokerRole();
      await identity.refresh();
      expect(identity.state, BrokerIdentityState.onboarding);
      gateway.emit('uid-b');
      await pumpEventQueue();
      expect(identity.state, BrokerIdentityState.roleSelection);
    });

    test('suspended broker is routed to the suspension gate', () async {
      server = AccountServer(role: 'suspended');
      await boot();
      expect(identity.state, BrokerIdentityState.suspended);
      expect(identity.api, isNotNull);
      await expectLater(identity.selectDealBrokerRole(), throwsStateError);
    });
  });

  group('account entry and role selection BLoCs', () {
    test('cancelled sign-in is reported as cancelled, not failed', () async {
      final actions = FakeActions()..outcome = SignInOutcome.cancelled;
      final bloc = AccountEntryBloc(actions);
      addTearDown(bloc.close);
      final states = bloc.stream.take(2).toList();
      bloc.add(const AccountEntryGoogleRequested());
      expect((await states).map((s) => s.status),
          [AccountEntryStatus.submitting, AccountEntryStatus.cancelled]);
    });
    test('provider failure is reported without retry', () async {
      final actions = FakeActions()..error = StateError('provider');
      final bloc = AccountEntryBloc(actions);
      addTearDown(bloc.close);
      final states = bloc.stream.take(2).toList();
      bloc.add(const AccountEntryGoogleRequested());
      expect((await states).last.status, AccountEntryStatus.failed);
    });
    test('invalid account name never reaches the use case', () async {
      final actions = FakeActions();
      final bloc = AccountEntryBloc(actions);
      addTearDown(bloc.close);
      final next = bloc.stream.first;
      bloc.add(const AccountEntryCreateRequested('', 'Display'));
      expect((await next).nameError, AccountNameError.firstNameRequired);
      expect(actions.created, isEmpty);
    });
    test('valid account creation dispatches once', () async {
      final actions = FakeActions();
      final bloc = AccountEntryBloc(actions);
      addTearDown(bloc.close);
      final states = bloc.stream.take(2).toList();
      bloc.add(const AccountEntryCreateRequested('Amina', 'Amina T'));
      await states;
      expect(actions.created, [['Amina', 'Amina T']]);
    });
    test('role selection success and failure', () async {
      final ok = FakeActions();
      final bloc = RoleSelectionBloc(ok);
      addTearDown(bloc.close);
      final states = bloc.stream.take(2).toList();
      bloc.add(const RoleSelectionDealBrokerChosen());
      expect((await states).map((s) => s.submitting), [true, false]);
      expect(ok.roleSelections, 1);
      final failing = RoleSelectionBloc(FakeActions()..error = StateError('changed'));
      addTearDown(failing.close);
      final failed = failing.stream.take(2).toList();
      failing.add(const RoleSelectionDealBrokerChosen());
      expect((await failed).last, isA<RoleSelectionState>().having((s) => s.failed, 'failed', isTrue));
    });
  });

  group('widgets', () {
    Widget host(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
        theme: shehnatTheme(), locale: locale, supportedLocales: const [Locale('en'), Locale('ar')],
        home: Scaffold(body: SingleChildScrollView(child: child)));

    testWidgets('role selection offers Deal Broker and explains the shared identity', (tester) async {
      final actions = FakeActions();
      await tester.pumpWidget(host(RoleSelectionPanel(actions: actions)));
      expect(find.text('Investor'), findsOneWidget);
      await tester.tap(find.text('Continue as Deal Broker'));
      await tester.pump();
      expect(actions.roleSelections, 1);
    });

    testWidgets('account creation shows field validation', (tester) async {
      final actions = FakeActions();
      await tester.pumpWidget(host(AccountEntryPanel(actions: actions, mode: AccountEntryMode.createAccount)));
      await tester.tap(find.text('Create account'));
      await tester.pump();
      expect(find.text('Enter your first name.'), findsOneWidget);
      expect(actions.created, isEmpty);
      expect(find.byType(BlocProvider<AccountEntryBloc>), findsOneWidget);
    });

    testWidgets('sign-in cancellation message', (tester) async {
      final actions = FakeActions()..outcome = SignInOutcome.cancelled;
      await tester.pumpWidget(host(AccountEntryPanel(actions: actions, mode: AccountEntryMode.signIn)));
      await tester.tap(find.text('Sign in with Google'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Sign-in was cancelled.'), findsOneWidget);
    });
  });
}
