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
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../tool/component_gallery.dart';
import '../investor_registration_test.dart' show RegistrationRepo;
import '../restored_ui_matrix_fixture.dart';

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
    final arabic=services.FontLoader('packages/shehnat_ui/IBM Plex Sans Arabic')
      ..addFont(services.rootBundle.load(
        'packages/shehnat_ui/assets/fonts/IBMPlexSansArabic-Regular.ttf'));
    await arabic.load();
    final icons=services.FontLoader('MaterialIcons')
      ..addFont(services.rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    // Material roles outside the explicit theme must not render as Ahem blocks.
    final fallback=services.FontLoader('Roboto')
      ..addFont(services.rootBundle.load('packages/shehnat_ui/assets/fonts/Inter.ttf'));
    await fallback.load();
  });
  for (final viewport in <String, Size>{
    'mobile': const Size(390, 844),
    'desktop': const Size(1440, 1000),
  }.entries) {
    testWidgets('capture all 21 Investor routes ${viewport.key}', (tester) async {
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
      // Capture the actual visible scrollable viewport with overlapping
      // intervals, not a stitched or synthesized full-page image. Rewind
      // after capture so subsequent route interactions are unchanged.
      Future<void> capturePageScroll(String name) async {
        final content=find.byType(InvestorContent);
        // Welcome and login use the viewport-filling authentication scroll
        // frame; all other routes use InvestorContent.
        final viewport=content.evaluate().isNotEmpty
            ? find.descendant(of:content.last,matching:find.byType(Scrollable)).first
            : find.byType(Scrollable).first;
        expect(viewport,findsOneWidget);
        final position=tester.state<ScrollableState>(viewport).position;
        expect(position.hasContentDimensions,isTrue);
        expect(position.axis,Axis.vertical);
        final original=position.pixels;
        var page=0;
        position.jumpTo(position.minScrollExtent);
        await settle();
        await capture('$name-scroll-00');
        while(position.pixels < position.maxScrollExtent-.5){
          final before=position.pixels;
          final next=(before+position.viewportDimension*.8)
              .clamp(position.minScrollExtent,position.maxScrollExtent).toDouble();
          position.jumpTo(next);
          await settle();
          expect(position.pixels,greaterThan(before),reason:'$name scroll must advance');
          page++;
          await capture('$name-scroll-${page.toString().padLeft(2,'0')}');
          // A runaway fixture or nonterminating scroll is a failed capture,
          // not a reason to silently omit the remaining content.
          expect(page,lessThanOrEqualTo(40),reason:'$name capture exceeded bounded fixture length');
        }
        expect(position.pixels,closeTo(position.maxScrollExtent,.5));
        position.jumpTo(original.clamp(position.minScrollExtent,position.maxScrollExtent).toDouble());
        await settle();
      }
      GoRouter router() => GoRouter.of(tester.element(find.byType(Scaffold).last));
      Future<void> go(String location) async {
        router().go(location);
        await settle();
        expect(router().routeInformationProvider.value.uri.toString(), location);
      }
      Future<void> tapVisible(Finder target) async {
        expect(target, findsOneWidget);
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
        await settle();
        expect(target.hitTestable(), findsOneWidget, reason: 'Action must be visible and unobscured');
        await tester.tap(target.hitTestable());
        await settle();
      }
      // All authentication inputs are local fixtures; no Firebase or live session.
      await tester.pumpWidget(RepaintBoundary(
        key: boundary,
        child: DemoRoot(prefs: prefs, clock: () => now,
          real: (_) => ShehnatInvestorApp(sessionRepository: registration)),
      ));
      await settle();
      // Google-capable startup now enters the redesigned login. Capture
      // the retained Welcome route explicitly, not as the default entry.
      expect(router().routeInformationProvider.value.uri.path, '/login');
      await go('/welcome');
      // Asset decoding is asynchronous in widget tests. Wait for the real
      // branded image before taking the first screenshot, not merely layout.
      await tester.runAsync(() async {
        await precacheImage(const AssetImage('assets/images/logo.png',
          package: 'shehnat_ui'), tester.element(find.byType(ShehnatLogo)));
      });
      await settle();
      final logoImage = find.descendant(of: find.byType(ShehnatLogo),
        matching: find.byType(RawImage));
      expect(logoImage, findsOneWidget);
      expect(tester.widget<RawImage>(logoImage).image, isNotNull);
      await capture('01-welcome');
      await capturePageScroll('01-welcome');
      await go('/login');
      await tester.runAsync(() async {
        await precacheImage(const AssetImage('assets/brand/login-ship.webp'),
          tester.element(find.byKey(const Key('login-reference-ship'))));
      });
      await settle();
      await capture('19-login');
      final loginScroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      expect(loginScroll.maxScrollExtent, lessThanOrEqualTo(1),
        reason: 'Normal login must fit the viewport');
      final loginLogo = tester.getRect(find.byKey(const Key('login-svg-logo')));
      final google = find.byKey(const Key('login-google'));
      final create = find.byKey(const Key('login-create-account'));
      final footer = tester.getRect(find.byKey(const Key('login-reference-footer')));
      expect(google.hitTestable(), findsOneWidget);
      expect(create.hitTestable(), findsOneWidget);
      expect(tester.getRect(google).bottom, lessThanOrEqualTo(tester.getRect(create).top));
      expect(loginLogo.bottom, lessThan(tester.getRect(google).top));
      expect(footer.bottom, closeTo(viewport.value.height, 1));
      expect(find.text(const InvestorStrings().retrySession), findsNothing);
      await capturePageScroll('19-login');
      registration.uid = 'google-user';
      registration.failure = const RegistrationRequired('google-user');
      final copy = InvestorStrings.of(tester.element(find.byType(Scaffold).last));
      await tapVisible(find.text(copy.signInWithGoogle));
      expect(router().routeInformationProvider.value.uri.path, '/register');
      await capture('20-registration');
      await capturePageScroll('20-registration');
      await tapVisible(find.text(copy.createInvestorAccount));
      await capture('22-registration-validation');
      await capturePageScroll('22-registration-validation');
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
      await tester.runAsync(() async {
        for (final art in InvestorIllustration.values) {
          await precacheImage(AssetImage(InvestorHeroArt.assetPath(art)),
            tester.element(find.byType(Scaffold).last));
        }
      });
      await settle();
      await capture('27-first-home-demo-invitation');
      await capturePageScroll('27-first-home-demo-invitation');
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
      };
      for (final screen in screens.entries) {
        await go(screen.value);
        expect(find.byKey(const Key('demo-banner')), findsOneWidget);
        await capture(screen.key);
        await capturePageScroll(screen.key);
      }
      await go('/shipments/$id/invest');
      final amount = find.descendant(
        of: find.byKey(const Key('participation-amount')),
        matching: find.byType(EditableText));
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '1000');
      await tapVisible(find.text(copy.reviewContribution));
      await capture('23-contribution-review');
      await capturePageScroll('23-contribution-review');
      await tapVisible(find.byType(CheckboxListTile));
      expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
      await tapVisible(find.text(copy.confirmContribution));
      expect(find.text(copy.contributionConfirmed), findsOneWidget);
      await capture('24-contribution-receipt');
      await capturePageScroll('24-contribution-receipt');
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
    testWidgets('capture restored routes Mint RTL large text ${viewport.key}', (tester) async {
      await exerciseRestoredRoutes(tester, size: viewport.value, mint: true,
        direction: TextDirection.rtl, scale: 2, checkGuidelines: false,
        capture: (name) => expectLater(find.byKey(restoredMatrixBoundary),
          matchesGoldenFile('candidates/${viewport.key}-mint-rtl-$name.png')));
    });
    testWidgets('capture large-text Mint financial summary ${viewport.key}',(tester)async{
      tester.view.physicalSize=viewport.value;
      tester.view.devicePixelRatio=1;
      addTearDown(tester.view.reset);
      const key=ValueKey('mint-large-text');
      await tester.pumpWidget(RepaintBoundary(key:key,child:MaterialApp(
        debugShowCheckedModeBanner:false,theme:investorTheme(mint:true),
        home:Builder(builder:(context)=>MediaQuery(
          data:MediaQuery.of(context).copyWith(textScaler:const TextScaler.linear(2)),
          child:const Scaffold(body:SingleChildScrollView(padding:EdgeInsets.all(16),child:Column(
            crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              ShehnatSummaryCard(title:'Recorded capital',primary:ShehnatDisplayValue('Net capital',r'$90071992547412.93',numeric:true),
                metrics:[ShehnatDisplayValue('Recorded refunds',r'$0.05',numeric:true)],metadata:['Synthetic visual fixture only.']),
              SizedBox(height:16),
              ShehnatCallout(message:'Recorded amounts are not forecasts or external payments.'),
            ]))))))));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      expect(find.text(r'$90071992547412.93'),findsOneWidget);
      await expectLater(find.byKey(key),matchesGoldenFile('candidates/${viewport.key}-28-mint-large-text.png'));
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets('capture representative component states ${viewport.key}', (tester) async {
      tester.view.physicalSize = viewport.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const boundary = ValueKey('dimensions-states');
      await tester.pumpWidget(RepaintBoundary(key: boundary,
        child: MaterialApp(theme: investorTheme(),debugShowCheckedModeBanner:false,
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
    testWidgets('capture actual isolated gallery ${viewport.key}', (tester) async {
      tester.view.physicalSize = viewport.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const galleryRoot = ValueKey('gallery-root-capture');
      await tester.pumpWidget(const RepaintBoundary(key: galleryRoot, child: InvestorComponentGallery()));
      final cubit = tester.element(find.byType(MaterialApp)).read<GalleryCubit>();
      await tester.runAsync(() async {
        for (final art in InvestorIllustration.values) {
          await precacheImage(AssetImage(InvestorHeroArt.assetPath(art)),
            tester.element(find.byType(Scaffold).first));
        }
      });
      await tester.pump(const Duration(milliseconds: 250));
      await expectLater(find.byKey(galleryRoot), matchesGoldenFile(
        'candidates/${viewport.key}-gallery-controls.png'));
      for (final section in GallerySection.values) {
        cubit.change(section: section, reduced: true,
          width: viewport.key == 'mobile' ? 390 : 1200);
        await tester.pump();
        await tester.runAsync(() async {
          for (final art in InvestorIllustration.values) {
            await precacheImage(AssetImage(InvestorHeroArt.assetPath(art)),
              tester.element(find.byType(Scaffold).first));
          }
        });
        await tester.pump(const Duration(milliseconds: 250));
        final preview = find.byKey(const Key('gallery-preview'));
        await tester.ensureVisible(preview);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await expectLater(preview, matchesGoldenFile(
          'candidates/${viewport.key}-gallery-${section.name}.png'));
      }
      for (final section in [GallerySection.cards, GallerySection.shipment, GallerySection.financial]) {
        cubit.change(section: section, dark: true, arabic: true, rtl: true, scale: 2, reduced: true);
        await tester.pumpAndSettle();
        final preview = find.byKey(const Key('gallery-preview'));
        await tester.ensureVisible(preview);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await expectLater(preview, matchesGoldenFile(
          'candidates/${viewport.key}-gallery-mint-rtl-${section.name}.png'));
      }
      // Independent appearance and state captures, not only coupled Mint/RTL.
      for (final fixture in [
        (name: 'dark-en-ltr-demo', section: GallerySection.cards, dark: true, arabic: false, rtl: false, demo: true, scale: 1.0, state: GalleryState.ready),
        (name: 'light-ar-rtl-large', section: GallerySection.navigation, dark: false, arabic: true, rtl: true, demo: false, scale: 2.0, state: GalleryState.ready),
        (name: 'light-en-ltr-115', section: GallerySection.navigation, dark: false, arabic: false, rtl: false, demo: false, scale: 1.15, state: GalleryState.ready),
        (name: 'loading-buttons', section: GallerySection.buttons, dark: false, arabic: false, rtl: false, demo: false, scale: 1.0, state: GalleryState.loading),
        (name: 'error-feedback', section: GallerySection.feedback, dark: false, arabic: false, rtl: false, demo: true, scale: 1.0, state: GalleryState.error),
        (name: 'restricted-feedback', section: GallerySection.feedback, dark: true, arabic: false, rtl: false, demo: false, scale: 1.0, state: GalleryState.restricted),
      ]) {
        cubit.change(section: fixture.section, dark: fixture.dark,
          arabic: fixture.arabic, rtl: fixture.rtl, demo: fixture.demo,
          scale: fixture.scale, sampleState: fixture.state, reduced: true);
        await tester.pump();
        // Loading deliberately animates: never pumpAndSettle that state.
        await tester.pump(const Duration(milliseconds: 250));
        final preview = find.byKey(const Key('gallery-preview'));
        await tester.ensureVisible(preview);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: fixture.name);
        await expectLater(preview, matchesGoldenFile(
          'candidates/${viewport.key}-gallery-${fixture.name}.png'));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
