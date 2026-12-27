import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'information_assertions.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/login_svg_logo.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'participation_test.dart' show start, reveal;
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'participation_fixtures.dart';

AccessReady account(String kyc,{String status='active',bool equity=false})=>AccessReady(
  const Account(id:'account',accountType:'customer',partyId:'party',permissions:['investment.create']),
  Party(id:'party',firstName:'Amina',lastName:null,displayName:'Amina',
    preferredLanguage:null,status:status,kycStatus:kyc,version:1,equityEligible:equity));
PortfolioData holdings({String? status,bool more=false})=>PortfolioData.fromJson({
  'items': [if(status!=null){...holdingFixture(),'status':status}], 'hasMore':more,
});
PostedReturnsSummary posted()=>PostedReturnsSummary.fromJson({
  'allocationCount':'1','capitalCents':'5000','profitLossCents':'-100','payoutCents':'4900',
  'snapshot':List.filled(64,'a').join(),
});

void main(){
  testWidgets('hiding the balance leaves an empty space of the same size', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = InvestorFixture();
    await start(tester, fixture);
    final art = find.byKey(const Key('home-wallet-art'));
    expect(art, findsOneWidget);
    expect(tester.widget<InvestorHeroArt>(art).illustration,
      InvestorIllustration.wallet);
    final toggle = find.byKey(const Key('home-wallet-privacy'));
    final panel = find.byType(HomeWalletOverview);
    final corner = tester.getTopRight(panel);
    expect((tester.getTopRight(toggle) - corner).distance, lessThan(8));
    final artAt = tester.getRect(art);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final hiddenArt = tester.getRect(art);
    expect(
      (tester.getCenter(art).dx - tester.getCenter(panel).dx).abs(),
      lessThan(2),
    );
    expect(hiddenArt.top, artAt.top);
    // Nothing is written in its place; only screen readers are told.
    expect(find.descendant(of: panel, matching: find.textContaining('hidden')), findsNothing);
    expect(find.descendant(of: panel, matching: find.textContaining(r'$')), findsNothing);
    expect(find.bySemanticsLabel('Balance hidden.'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getRect(art), artAt);
    expect(fixture.postedKeys, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('wallet privacy removes account amounts across Home',(tester)async{
    final fixture=InvestorFixture();
    await start(tester,fixture);
    final panel=find.byType(HomeWalletOverview);
    final toggle=find.byKey(const Key('home-wallet-privacy'));
    await reveal(tester,toggle);
    expect(find.descendant(of:panel,matching:find.text(r'$1,000.00')),findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.descendant(of:panel,matching:find.byType(ShehnatKpiCard)),findsNothing);
    expect(find.descendant(of:panel,matching:find.byType(ShehnatMetricGroup)),findsNothing);
    expect(find.descendant(of:panel,matching:find.text(r'$1,000.00')),findsNothing);
    expect(find.byKey(const Key('home-wallet-hidden')),findsOneWidget);
    expect(find.text('Recorded contributions'), findsNothing);
    expect(find.text('Posted profit / loss'), findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.descendant(of:panel,matching:find.text(r'$1,000.00')),findsOneWidget);
    expect(fixture.postedKeys,isEmpty);
  });
  testWidgets('Home preview shows goods, route, funding and the investors’ share', (tester) async {
    final fixture = InvestorFixture();
    await start(tester, fixture);
    final card = find.byType(OpportunityCard).first;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    final journey = tester.widget<OpportunityJourney>(
      find.descendant(of: card, matching: find.byType(OpportunityJourney)),
    );
    expect(journey.origin, 'India');
    expect(journey.destination, 'United Arab Emirates');
    Finder inCard(Finder matching) =>
        find.descendant(of: card, matching: matching);
    expect(inCard(find.text('UAE')), findsOneWidget);
    expect(inCard(find.text('60%')), findsOneWidget);
    expect(inCard(find.text('45 days')), findsOneWidget);
    expect(inCard(find.text(r'Funded: $200/$1,000 (20%)')), findsOneWidget);
    expect(
      tester.widget<InvestorHeroArt>(inCard(find.byType(InvestorHeroArt)))
          .illustration,
      InvestorIllustration.goods,
    );
    final ship = tester.widget<ShehnatShipProgressIndicator>(
      inCard(find.byType(ShehnatShipProgressIndicator)),
    );
    expect(ship.basisPoints, 2000);
    for (final removed in [
      'Capital is at risk.',
      'Minimum contribution',
      'Investor profit share',
      'Planned, after full funding',
    ]) {
      expect(inCard(find.text(removed)), findsNothing);
    }
    expect(fixture.postedKeys, isEmpty);
  });
  test('days to the trade start count calendar days and stop once it passed', () {
    final listing = ListingSummary.fromJson({
      ...listingFixture(),
      'trade_start_date': '2027-01-10',
    });
    expect(listing.daysToStart(DateTime(2026, 12, 25, 23, 59)), 16);
    expect(listing.daysToStart(DateTime(2027, 1, 9)), 1);
    expect(listing.daysToStart(DateTime(2027, 1, 10, 18)), 0);
    expect(listing.daysToStart(DateTime(2027, 1, 11)), isNull);
    expect(
      ListingSummary.fromJson(listingFixture()).daysToStart(DateTime(2027)),
      isNull,
    );
  });
  testWidgets('Home card counts down to the trade start when it has one', (
    tester,
  ) async {
    final start16 = DateTime.now().add(const Duration(days: 16));
    String two(int n) => '$n'.padLeft(2, '0');
    final fixture = InvestorFixture()
      ..intercept = (request) async => request.url.path == '/api/v1/listings'
          ? http.Response(
              jsonEncode({
                'items': [
                  {
                    ...listingFixture(),
                    'trade_start_date':
                        '${start16.year}-${two(start16.month)}-${two(start16.day)}',
                  },
                ],
                'hasMore': false,
              }),
              200,
            )
          : null;
    await start(tester, fixture);
    expect(find.text('Funding ETA 16 days', skipOffstage: false), findsOneWidget);
    // Without a date there is no line, rather than a guess.
    await tester.pumpWidget(const SizedBox());
    await start(tester, InvestorFixture());
    expect(find.textContaining('ETA', skipOffstage: false), findsNothing);
  });
  testWidgets('posted loss appears only for a recorded allocation', (tester) async {
    final fixture = InvestorFixture()..statementJourney = true;
    await start(tester, fixture);
    final panel = find.byType(HomeWalletOverview);
    expect(find.descendant(of: panel, matching: find.text('Posted profit / loss')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text(r'-$1.01')), findsOneWidget);
    expect(fixture.postedKeys, isEmpty);
  });
  testWidgets('wallet card shows active capital and settled result', (
    tester,
  ) async {
    final fixture = InvestorFixture()..statementJourney = true;
    await start(tester, fixture);
    final figures = find.descendant(
      of: find.byType(HomeWalletOverview),
      matching: find.byType(ShehnatMetricGroup),
    );
    expect(
      tester.widget<ShehnatMetricGroup>(figures).items.map((i) => i.label),
      ['In active shipments', 'Posted profit / loss'],
    );
  });
  testWidgets('wallet card still explains money on hold', (tester) async {
    final fixture = InvestorFixture()
      ..intercept = (request) async => request.url.path == '/api/v1/me/wallet'
          ? http.Response(
              jsonEncode({
                'currency': 'USD',
                'walletBalanceCents': '98999',
                'withdrawalHoldCents': '1001',
                'complianceHoldCents': '500',
                'withdrawalRestricted': false,
                'financialExecutionEnabled': true,
              }),
              200,
            )
          : null;
    await start(tester, fixture);
    expectMetric(tester, 'Withdrawal holds', r'$10.01', count: 1);
    expectMetric(tester, 'Compliance holds', r'$5.00', count: 1);
  });
  for (final verified in [false, true]) {
    testWidgets(
      'a missing wallet is ${verified ? 'an error after' : 'expected before'} '
      'verification',
      (tester) async {
        final fixture = InvestorFixture(verified: verified)
          ..intercept = (request) async =>
              request.url.path == '/api/v1/me/wallet'
              ? http.Response('{"code":"wallet_not_provisioned"}', 409)
              : null;
        await start(tester, fixture);
        const copy = InvestorStrings();
        final error = find.text(copy.homeBalanceUnknown);
        final prompt = find.byType(InvestorKycCard);
        expect(error, verified ? findsOneWidget : findsNothing);
        expect(prompt, verified ? findsNothing : findsOneWidget);
      },
    );
  }
  testWidgets('wallet leaves out settlements until one is posted', (
    tester,
  ) async {
    await start(tester, InvestorFixture());
    expect(find.text('Settlements'), findsNothing);
    expect(find.text('Posted profit / loss'), findsNothing);
    expect(find.text('View posted settlements'), findsNothing);
    await tester.tap(find.byKey(const Key('home-wallet-privacy')));
    await tester.pumpAndSettle();
    expect(find.text('View posted settlements'), findsOneWidget);
  });
  testWidgets('wallet shows only the balance when nothing is invested', (
    tester,
  ) async {
    final fixture = InvestorFixture()
      ..intercept = (request) async => request.url.path == '/api/v1/me/portfolio'
          ? http.Response('{"items":[],"hasMore":false}', 200)
          : null;
    await start(tester, fixture);
    final panel = find.byType(HomeWalletOverview);
    expect(find.descendant(of: panel, matching: find.text(r'$1,000.00')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.byType(ShehnatMetricGroup)), findsNothing);
    expect(find.textContaining('Available'), findsNothing);
  });
  testWidgets('wallet says so when settlements cannot be read', (tester) async {
    final fixture = InvestorFixture()
      ..intercept = (request) async =>
          request.url.path == '/api/v1/me/returns/summary'
          ? http.Response('{"code":"unavailable"}', 503)
          : null;
    await start(tester, fixture);
    final panel = find.byType(HomeWalletOverview);
    expect(find.descendant(of: panel, matching: find.text('Settlements')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text('Unavailable')), findsOneWidget);
  });
  testWidgets('Home reloads by pulling down, without a button', (tester) async {
    var reads = 0;
    final fixture = InvestorFixture()
      ..intercept = (request) async {
        if (request.url.path == '/api/v1/me/wallet') reads++;
        return null;
      };
    await start(tester, fixture);
    expect(find.byIcon(Icons.refresh), findsNothing);
    final before = reads;
    await tester.fling(find.byType(HomeWalletOverview), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(reads, before + 1);
  });
  testWidgets('Home keeps settled figures when the wallet fails', (tester) async {
    final fixture = InvestorFixture()
      ..statementJourney = true
      ..intercept = (request) async => request.url.path == '/api/v1/me/wallet'
          ? http.Response('{"code":"unavailable"}', 503)
          : null;
    await start(tester, fixture);
    expect(find.text(r'$48.99'), findsOneWidget);
    expect(find.text(r'Capital $50.00 · Loss $1.01'), findsOneWidget);
    expect(find.text('View posted settlements'), findsOneWidget);
  });
  testWidgets('Home still warns when settled records disagree', (tester) async {
    final fixture = InvestorFixture()
      ..statementJourney = true
      ..intercept = (request) async =>
          request.url.path == '/api/v1/me/returns/summary'
          ? http.Response(
              jsonEncode({
                'allocationCount': '1',
                'capitalCents': '5000',
                'profitLossCents': '-101',
                'payoutCents': '4899',
                'snapshot': List.filled(64, 'f').join(),
              }),
              200,
            )
          : null;
    await start(tester, fixture);
    expect(
      find.textContaining('do not match your statement yet'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('home-wallet-privacy')));
    await tester.pumpAndSettle();
    expect(find.byType(PayoutFigures), findsNothing);
  });
  testWidgets('unverified Home omits money command shortcuts',(tester)async{
    final fixture=InvestorFixture(verified:false);
    await start(tester,fixture);
    expect(find.text('Add funds'),findsNothing);
    expect(find.text('Withdraw'),findsNothing);
    expect(fixture.postedKeys,isEmpty);
  });
  HomeAction? action(AccessState a,{String? id='account'})=>
      chooseHomeAction(access:a,accountId:id);
  test('Home asks for action only when something needs doing',(){
    expect(action(account('not_submitted')),HomeAction.startVerification);
    expect(action(account('draft')),HomeAction.resumeVerification);
    expect(action(account('under_review')),HomeAction.reviewStatus);
    expect(action(account('returned')),HomeAction.corrections);
    expect(action(account('returned',status:'suspended')),HomeAction.restricted);
    expect(action(account('approved',status:'suspended')),HomeAction.restricted);
    expect(action(account('approved'),id:'other'),HomeAction.refresh);
    expect(action(const AccessUnavailable()),HomeAction.refresh);
    expect(action(const AccessLoading()),isNull);
    expect(action(account('approved')),isNull);
    expect(action(account('approved',equity:true)),isNull);
  });
  testWidgets('Home greets the investor and hides an empty action panel',(tester)async{
    await start(tester,InvestorFixture());
    expect(find.text('SHEHNAT'),findsNothing);
    expect(find.text('Overview'),findsNothing);
    expect(find.text('Welcome back'),findsNothing);
    expect(find.textContaining('Hi, '),findsOneWidget);
    expect(find.text('Account actions',skipOffstage:false),findsNothing);
    // Horizontal Shehnat logo sits cleanly inside the AppBar on the left.
    final logoFinder = find.byType(HorizontalSvgLogo);
    expect(logoFinder, findsOneWidget);
    final appBar = find.byType(AppBar);
    expect(tester.getTopLeft(logoFinder).dx, lessThan(24));
    final greeting = find.textContaining('Hi, ');
    final card = find.byType(HomeWalletOverview);
    expect(
      tester.getTopLeft(greeting).dy - tester.getBottomLeft(appBar).dy,
      lessThan(ShehnatSpace.space1),
    );
    expect(tester.getBottomLeft(greeting).dy, lessThan(tester.getTopLeft(card).dy));
    expect(
      tester.getTopLeft(card).dy - tester.getBottomLeft(greeting).dy,
      greaterThanOrEqualTo(ShehnatSpace.space3),
    );
    expect(
      tester.getBottomRight(logoFinder).dy,
      lessThanOrEqualTo(tester.getBottomRight(appBar).dy),
    );
  });
  testWidgets('Home notification bell shows no unread count', (tester) async {
    final fixture = InvestorFixture()
      ..intercept = (request) async =>
          request.url.path == '/api/v1/me/notifications'
          ? http.Response(
              jsonEncode({'items': [], 'unreadCount': '120', 'hasMore': false}),
              200,
            )
          : null;
    await start(tester, fixture);
    final bell = find.byKey(const Key('home-notifications'));
    expect(bell, findsOneWidget);
    expect(find.descendant(of: bell, matching: find.byType(Badge)), findsNothing);
    expect(find.text('99+'), findsNothing);
  });
  testWidgets('Home shows account actions while verification is unfinished',(tester)async{
    await start(tester,InvestorFixture(verified:false));
    expect(find.text('Account actions',skipOffstage:false),findsOneWidget);
  });
  testWidgets('Account Settings toggles theme and default balance privacy', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/profile');
    await tester.pumpAndSettle();
    final settingsRow = find.text('Settings');
    await reveal(tester, settingsRow);
    await tester.tap(settingsRow);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-PROF-05')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-theme-dark')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byKey(const Key('screen-PROF-05')))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.byKey(const Key('settings-theme-light')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byKey(const Key('screen-PROF-05')))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byKey(const Key('settings-hide-balance-default')));
    await tester.pumpAndSettle();
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-wallet-hidden')), findsOneWidget);
    final art = find.byKey(const Key('home-wallet-art'));
    final panel = find.byType(HomeWalletOverview);
    expect(
      (tester.getCenter(art).dx - tester.getCenter(panel).dx).abs(),
      lessThan(2),
    );
    router.go('/wallet');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wallet-hidden')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Home lists 3 live shipments at most and links to My Shipments', (
    tester,
  ) async {
    final ids = [
      '00000000-0000-0000-0000-000000000101',
      '00000000-0000-0000-0000-000000000102',
      '00000000-0000-0000-0000-000000000103',
      '00000000-0000-0000-0000-000000000104',
    ];
    const closedId = '00000000-0000-0000-0000-000000000199';
    final fixture = InvestorFixture()
      ..intercept = (request) async {
        if (request.url.path == '/api/v1/me/portfolio') {
          return http.Response(
            jsonEncode({
              'items': [
                for (final (i, id) in ids.indexed)
                  {
                    ...holdingFixture(),
                    'id': id,
                    'name': 'Live shipment ${i + 1}',
                    'status': 'live',
                  },
                {
                  ...holdingFixture(),
                  'id': closedId,
                  'name': 'Closed shipment',
                  'status': 'completed',
                },
              ],
              'hasMore': false,
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/progress')) {
          final id = request.url.pathSegments[3];
          return http.Response(
            jsonEncode({
              'listingId': id,
              'listingVersionId': 'version-1',
              'stage': 1,
              'expectedCostCents': '100000',
              'expectedSaleCents': '120000',
              'paidExpenseCents': '1000',
              'receivedSaleCents': '0',
              'shipments': [],
            }),
            200,
          );
        }
        return null;
      };
    final router = await start(tester, fixture);
    Finder row(String id) => find.byKey(ValueKey('holding-$id-version-1'));
    for (final id in ids.take(3)) {
      expect(row(id), findsOneWidget);
    }
    expect(row(ids[3]), findsNothing);
    expect(row(closedId), findsNothing);
    final rows = find.descendant(of: row(ids[0]), matching: find.textContaining(r'$'));
    expect(rows, findsOneWidget);

    // Hiding the balance hides the amounts on the rows too.
    await reveal(tester, find.byKey(const Key('home-wallet-privacy')));
    await tester.tap(find.byKey(const Key('home-wallet-privacy')));
    await tester.pumpAndSettle();
    expect(rows, findsNothing);

    final all = find.byKey(const Key('home-shipments-show-all'));
    await reveal(tester, all);
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/portfolio');
    expect(tester.takeException(), isNull);
  });
  testWidgets('Home hides Your shipments when none is on-going', (tester) async {
    final fixture = InvestorFixture()
      ..intercept = (request) async => request.url.path.endsWith('/portfolio')
          ? http.Response(
              jsonEncode({
                'items': [{...holdingFixture(), 'status': 'completed'}],
                'hasMore': false,
              }),
              200,
            )
          : null;
    await start(tester, fixture);
    expect(find.byKey(const Key('home-shipments-show-all')), findsNothing);
    expect(find.text('Agricultural goods'), findsOneWidget); // the opportunity only
    expect(tester.takeException(), isNull);
  });
  test('recorded codes read as labels',(){
    const copy=InvestorStrings();
    expect(copy.recordLabel('photo_id'),'Photo ID');
    expect(copy.recordLabel('proof_of_address'),'Proof of address');
    expect(copy.recordLabel('shipment_contribution'),'Shipment invested');
    expect(copy.recordLabel('wallet_topup'),'Wallet top-up');
    expect(copy.recordLabel(''),'');
  });
  test('recorded stage labels never imply an external bank transfer',(){
    const copy=InvestorStrings();
    expect(copy.homeStage(0),'Funding open');
    expect(copy.homeStage(5),'Goods sold');
    expect(copy.homeStage(6),'Settled');
    expect(copy.homeStage(7),'Stage 7');
  });
}
