import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/guide/domain/guide_catalog.dart';
import 'package:shehnat_investor/features/guide/presentation/guide_learning_panel.dart';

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
}
