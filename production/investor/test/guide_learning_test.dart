import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/guide/domain/guide_catalog.dart';
import 'package:shehnat_investor/features/guide/presentation/guide_learning_panel.dart';
import 'package:shehnat_investor/features/guide/presentation/guide_page.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/session/session.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

const reviewedFixture = GuideArticle(id: 'test-wallet', revision: 2,
  language: 'en', topic: GuideTopic.wallet, title: 'Wallet fixture',
  body: 'Synthetic reviewed fixture for widget testing.',
  keywords: ['ledger', 'hold'], target: GuideTarget.wallet, approved: true);

void main() {
  test('unreviewed production drafts cannot enter published index', () {
    final catalog = GuideCatalog(guideEditorialDrafts);
    expect(catalog.search(language: 'en'), isEmpty);
    expect(catalog.search(language: 'ar'), isEmpty);
    expect(catalog.contextual(GuideContext.walletUnavailable, language: 'en'), isEmpty);
  });

  test('keyword and contextual selection only return reviewed locale', () {
    final catalog = GuideCatalog([...guideEditorialDrafts, reviewedFixture]);
    expect(catalog.search(language: 'en', query: 'LEDGER hold'), [reviewedFixture]);
    expect(catalog.contextual(GuideContext.walletUnavailable, language: 'en'), [reviewedFixture]);
    expect(catalog.contextual(GuideContext.demo, language: 'en'), isEmpty);
    expect(catalog.search(language: 'ar'), isEmpty);
  });

  testWidgets('learning progress and route authorization remain local', (tester) async {
    final progress = GuideProgressCubit();
    addTearDown(progress.close);
    var allowed = false;
    var opens = 0;
    Widget host() => MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: GuideLearningPanel(catalog: GuideCatalog([reviewedFixture]),
        progress: progress, canOpen: (_) => allowed, onOpen: (_) => opens++),
    )));
    await tester.pumpWidget(host());
    await tester.tap(find.text('Wallet fixture'));
    await tester.pumpAndSettle();
    expect(find.text('Open related screen'), findsNothing);
    await tester.tap(find.text('Mark article as read'));
    await tester.pumpAndSettle();
    expect(progress.state, {reviewedFixture.identity});
    expect(opens, 0);
    allowed = true;
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final open = find.text('Open related screen');
    expect(open, findsOneWidget);
    allowed = false;
    await tester.tap(open);
    expect(opens, 0);
    await tester.tap(find.text('Reset learning progress'));
    await tester.pumpAndSettle();
    expect(progress.state, isEmpty);
  });
  testWidgets('topic browsing only exposes reviewed English topics', (tester) async {
    const demoFixture = GuideArticle(id: 'test-demo', revision: 1,
      language: 'en', topic: GuideTopic.demo, title: 'Demo fixture',
      body: 'Synthetic reviewed fixture.', keywords: ['practice'],
      target: GuideTarget.profile, approved: true);
    const arabicFixture = GuideArticle(id: 'test-ar', revision: 1,
      language: 'ar', topic: GuideTopic.shipments, title: 'Arabic fixture',
      body: 'Synthetic fixture.', keywords: ['stage'],
      target: GuideTarget.portfolio, approved: true);
    final progress = GuideProgressCubit();
    addTearDown(progress.close);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: GuideLearningPanel(
        catalog: GuideCatalog([...guideEditorialDrafts, reviewedFixture,
          demoFixture, arabicFixture]),
        progress: progress, canOpen: (_) => false, onOpen: (_) {},
      ),
    ))));
    expect(find.text('Wallet fixture'), findsOneWidget);
    expect(find.text('Demo fixture'), findsOneWidget);
    expect(find.text('Arabic fixture'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Shipments'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Verification'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Wallet fixture'), findsOneWidget);
    expect(find.text('Demo fixture'), findsNothing);
    await tester.enterText(find.byType(TextField), 'practice');
    await tester.pumpAndSettle();
    expect(find.text('No reviewed articles match this view.'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'All topics'));
    await tester.pumpAndSettle();
    expect(find.text('Demo fixture'), findsOneWidget);
    expect(find.text('Wallet fixture'), findsNothing);
  });

  test('learning progress rejects unpublished and unsupported-language articles', () async {
    final progress = GuideProgressCubit();
    addTearDown(progress.close);
    const arabic = GuideArticle(id: 'ar-fixture', revision: 1,
      language: 'ar', topic: GuideTopic.wallet, title: 'Fixture',
      body: 'Synthetic test only.', keywords: [],
      target: GuideTarget.wallet, approved: true);
    for (final draft in guideEditorialDrafts) {
      progress.finish(draft);
    }
    progress.finish(arabic);
    expect(progress.state, isEmpty);
    progress.finish(reviewedFixture);
    final recorded = progress.state;
    progress.finish(reviewedFixture);
    expect(identical(progress.state, recorded), isTrue);
    expect(progress.state, {reviewedFixture.identity});
  });

  testWidgets('Guide announces changing search results without exposing drafts',
      (tester) async {
    final progress = GuideProgressCubit();
    addTearDown(progress.close);
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: GuideLearningPanel(
        catalog: GuideCatalog([...guideEditorialDrafts, reviewedFixture]),
        progress: progress, canOpen: (_) => false, onOpen: (_) {},
      ),
    ))));
    final count = find.text('1 reviewed article');
    expect(count, findsOneWidget);
    final live = find.ancestor(of: count, matching: find.byType(Semantics));
    expect(tester.widgetList<Semantics>(live).any(
      (node) => node.properties.liveRegion == true), isTrue);
    await tester.enterText(find.byType(TextField), 'no-match');
    await tester.pumpAndSettle();
    final empty = find.text('No reviewed articles match this view.');
    expect(empty, findsOneWidget);
    expect(tester.widgetList<Semantics>(find.ancestor(
      of: empty, matching: find.byType(Semantics))).any(
        (node) => node.properties.liveRegion == true), isTrue);
    expect(find.text('Wallet fixture'), findsNothing);
    expect(find.text('Wallet and holds'), findsNothing);
  });

  test('learning progress does not cross replacement sessions', () async {
    final scope = GuideSessionProgress();
    final first = Object();
    final progress = scope.forSession(first);
    progress.finish(reviewedFixture);
    expect(scope.forSession(first).state, {reviewedFixture.identity});
    scope.retainOnly(null);
    expect(progress.isClosed, isTrue);
    final second = scope.forSession(Object());
    expect(second.state, isEmpty);
    scope.retainOnly(null);
  });

  testWidgets('authenticated Guide route keeps unreviewed articles hidden',
      (tester) async {
    final fixture = InvestorFixture();
    final router = await start(tester, fixture);
    router.go('/profile/guide?context=verificationRequired');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-UX-GUIDE')), findsOneWidget);
    expect(find.text('Browse all topics'), findsOneWidget);
    expect(find.text('No reviewed articles match this view.'), findsOneWidget);
    expect(find.text('Identity and verification'), findsNothing);
    expect(fixture.postedKeys, isEmpty);
  });

  test('Guide extension preserves original route catalog and auth guards', () {
    expect(investorScreens, hasLength(18));
    expect(equityScreens, hasLength(3));
    expect(localUxScreens.single.id, 'UX-GUIDE');
    expect(screenById('UX-GUIDE').path, '/profile/guide');
    expect(redirectFor(const Session.signedOut(), '/profile/guide'), '/welcome');
    expect(redirectFor(const Session.signedIn('token'), '/profile/guide'), isNull);
    expect(guideContextFromName('unknown'), isNull);
  });

}
