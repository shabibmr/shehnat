// Explicit candidate capture only; never overwrite approved golden baselines.
import 'package:flutter/services.dart' as services;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_rules.dart';
import 'package:shehnat_investor/demo/demo_app.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../investor_registration_test.dart' show RegistrationRepo;
import 'package:shehnat_investor/demo/demo_learning.dart';
import 'package:shehnat_investor/features/guide/domain/guide_catalog.dart';
import 'package:shehnat_investor/features/guide/presentation/guide_learning_panel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Widget tests otherwise use the Ahem font, which is not reviewable UI.
    for (final family in ['Inter', 'Manrope']) {
      final loader = services.FontLoader('packages/shehnat_ui/$family')
        ..addFont(services.rootBundle.load(
          'packages/shehnat_ui/assets/fonts/$family.ttf'));
      await loader.load();
    }
  });
  for (final viewport in <String, Size>{
    'mobile': const Size(390, 844),
    'desktop': const Size(1440, 1000),
  }.entries) {
    testWidgets('capture 21 original routes and local Guide ${viewport.key}', (tester) async {
      tester.view.physicalSize = viewport.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2027, 1, 10, 9);
      final registration = RegistrationRepo()..uid = null;
      const boundary = ValueKey('modern-light-candidate');
      Future<void> settle() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      Future<void> capture(String name) async {
        expect(tester.takeException(), isNull, reason: name);
        await expectLater(find.byKey(boundary),
          matchesGoldenFile('candidates/${viewport.key}-$name.png'));
      }
      GoRouter router() => GoRouter.of(tester.element(find.byType(Scaffold).last));
      Future<void> go(String location) async {
        router().go(location);
        await settle();
        expect(router().routeInformationProvider.value.uri.toString(), location);
      }
      Future<void> tapVisible(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await settle();
      }
      // All authentication inputs are local fixtures; no Firebase or live session.
      await tester.pumpWidget(RepaintBoundary(
        key: boundary,
        child: DemoRoot(prefs: prefs, clock: () => now,
          real: (_) => ShehnatInvestorApp(sessionRepository: registration)),
      ));
      await settle();
      await capture('01-welcome');
      await go('/login');
      await capture('19-login');
      registration.uid = 'google-user';
      registration.failure = const RegistrationRequired('google-user');
      final copy = InvestorStrings.of(tester.element(find.byType(Scaffold).last));
      await tapVisible(find.text(copy.continueWithGoogle));
      expect(router().routeInformationProvider.value.uri.path, '/register');
      await capture('20-registration');
      await tapVisible(find.text(copy.createInvestorAccount));
      await capture('22-registration-validation');
      await tapVisible(find.text(copy.cancelRegistration));
      expect(router().routeInformationProvider.value.uri.path, '/welcome');

      // Seed one genuine demo-engine holding; never call a real API.
      final engine = DemoEngine.fresh(now);
      final holding = engine.deals.first;
      final heldId = holding['id'] as String;
      engine.contribute(heldId, holding['minimum'] as int, 'visual-seed');
      await prefs.setString('${demoPrefixFor(demoAccountId)}state', engine.encode());
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(RepaintBoundary(key: boundary,
        child: DemoRoot(prefs: prefs, clock: () => now,
          real: (_) => ShehnatInvestorApp(sessionRepository: const DemoSessionRepository(),
            createClient: (token) => ApiClient(baseUrl: 'https://demo.invalid', token: token,
              httpClient: DemoBackend(() => DemoEngine.fresh(now), clock: () => now))),
        ),
      ));
      await settle();
      await capture('27-first-home-demo-invitation');
      await tapVisible(find.byKey(const Key('try-demo')));
      expect(find.byKey(const Key('demo-banner')), findsOneWidget);
      final state = DemoEngine.restore(prefs.getString('${demoPrefixFor(demoAccountId)}state'))!;
      final id = state.deals.last['id'] as String;
      final screens = <String, String>{
        '02-home': '/home',
        '03-shipments': '/shipments',
        '04-shipment': '/shipments/$id',
        '05-participation': '/shipments/$id/invest',
        '06-portfolio': '/portfolio',
        '21-investment-detail': '/portfolio/$heldId',
        '07-wallet': '/wallet',
        '08-top-up': '/wallet/add',
        '09-withdrawal': '/wallet/withdraw',
        '10-profile': '/profile',
        '11-bank-accounts': '/profile/bank-accounts',
        '12-documents': '/profile/documents',
        '13-notifications': '/profile/notifications',
        '14-kyc-status': '/kyc/status',
        '15-kyc': '/kyc',
        '16-equity': '/profile/equity',
        '17-capital': '/profile/equity/capital',
        '18-treasury': '/profile/equity/treasury',
        '28-guide': '/profile/guide',
      };
      for (final screen in screens.entries) {
        await go(screen.value);
        expect(find.byKey(const Key('demo-banner')), findsOneWidget);
        await capture(screen.key);
      }
      await go('/profile/guide?context=demo');
      await capture('29-guide-context');
      await tapVisible(find.byKey(const Key('demo-first-trade')));
      await capture('30-demo-practice');
      final rate = find.byKey(const Key('hypothetical-rate'));
      await tester.ensureVisible(rate);
      await tester.enterText(rate, '-10');
      await settle();
      await tester.ensureVisible(find.text(r'$900.00'));
      await settle();
      await capture('31-hypothetical-loss');
      await tapVisible(find.byKey(const Key('demo-first-trade')));
      await go('/profile');
      await tapVisible(find.byKey(const Key('local-mint-appearance')));
      await capture('32-profile-mint');
      await go('/profile/guide');
      await capture('33-guide-mint');
      await go('/profile');
      await tapVisible(find.byKey(const Key('local-mint-appearance')));
      await go('/shipments/$id/invest');
      final amount = find.descendant(
        of: find.byKey(const Key('participation-amount')),
        matching: find.byType(EditableText));
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '1000');
      await tapVisible(find.text(copy.reviewContribution));
      await capture('23-contribution-review');
      await tapVisible(find.byType(Checkbox));
      await tapVisible(find.text(copy.confirmContribution));
      await capture('24-contribution-receipt');
      await go('/profile');
      await tapVisible(find.text(copy.resetDemo));
      expect(find.byType(AlertDialog), findsOneWidget);
      await capture('25-reset-confirmation');
      await tapVisible(find.descendant(of: find.byType(AlertDialog),
        matching: find.text(copy.back)));
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      await tester.pumpWidget(const SizedBox());
      await registration.changes.close();
    });
    testWidgets('capture representative component states ${viewport.key}', (tester) async {
      tester.view.physicalSize = viewport.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const boundary = ValueKey('dimensions-states');
      await tester.pumpWidget(RepaintBoundary(key: boundary,
        child: MaterialApp(theme: shehnatTheme(),
          home: Scaffold(body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const ShehnatEmptyState(title: 'No recorded documents',
                illustration: ShehnatArt.documents),
              const ShehnatCallout(lead: 'Unable to load',
                message: 'Recorded data is unavailable. Retry the read.',
                tone: ShehnatCalloutTone.error),
              const SizedBox(height: 16),
              const ShehnatButton(label: 'Review withdrawal',
                illustration: ShehnatArt.withdraw, onPressed: null),
              const SizedBox(height: 16),
              ShehnatButton(label: 'Submitting', loading: true,
                illustration: ShehnatArt.documents, onPressed: () {}),
              const SizedBox(height: 16),
              const Wrap(spacing: 8, children: [
                ChoiceChip(label: Text('All holdings'), selected: true),
                ChoiceChip(label: Text('Completed'), selected: false),
              ]),
            ]),
          )),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(boundary),
        matchesGoldenFile('candidates/${viewport.key}-26-component-states.png'));
      await tester.pumpWidget(const SizedBox());
    });
  }
  // Explicit candidate-only component captures: no approved baseline is written.
  for (final mint in [false, true]) {
    for (final viewport in <String, Size>{
      'compact': const Size(320, 700),
      'tablet': const Size(768, 1024),
      'wide': const Size(1440, 900),
    }.entries) {
      testWidgets('capture local extension components ${viewport.key} mint=$mint at 200%',
          (tester) async {
        tester.view.physicalSize = viewport.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final progress = GuideProgressCubit();
        addTearDown(progress.close);
        const boundary = ValueKey('local-extension-candidate');
        final prefix = 'candidates/${viewport.key}-${mint ? 'mint' : 'light'}-200';
        Widget host(Widget body) => RepaintBoundary(key: boundary,
          child: MaterialApp(theme: shehnatTheme(mint: mint),
            home: Builder(builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
              child: Scaffold(body: SingleChildScrollView(
                padding: const EdgeInsets.all(16), child: body)),
            )),
          ));
        await tester.pumpWidget(host(GuideLearningPanel(
          catalog: GuideCatalog(guideEditorialDrafts), progress: progress,
          canOpen: (_) => false, onOpen: (_) {},
        )));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(find.byKey(boundary), matchesGoldenFile('$prefix-guide.png'));
        await tester.pumpWidget(host(const DemoLearningPanel(
          snapshot: DemoJourneySnapshot(contributed: false, funded: false,
            stages: [], posted: false),
        )));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(find.byKey(boundary), matchesGoldenFile('$prefix-demo.png'));
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

}
