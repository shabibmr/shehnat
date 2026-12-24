import 'information_assertions.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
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
  testWidgets('wallet shows decorative art only alongside visible balance', (tester) async {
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
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(art, findsNothing);
    expect(fixture.postedKeys, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('wallet privacy removes account amounts across Home',(tester)async{
    final fixture=InvestorFixture();
    final router=await start(tester,fixture);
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
    final open=find.text('Open wallet');
    await reveal(tester,open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path,'/wallet');
    expect(fixture.postedKeys,isEmpty);
  });
  testWidgets('Home preview uses authoritative route, status and risk copy', (tester) async {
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
    expect(find.descendant(of: card, matching: find.text('Funding open')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Capital is at risk.')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('after full funding')), findsOneWidget);
    expect(fixture.postedKeys, isEmpty);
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
      ['In active shipments (loaded)', 'Posted profit / loss'],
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
  testWidgets('Home shows the settlement summary once', (tester) async {
    await start(tester, InvestorFixture());
    expect(find.text('Posted settlement summary'), findsOneWidget);
    expect(find.text('No posted settlements'), findsOneWidget);
    expect(find.text('View posted settlements'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-wallet-privacy')));
    await tester.pumpAndSettle();
    expect(find.text('Posted settlement summary'), findsNothing);
    expect(find.text('View posted settlements'), findsOneWidget);
  });
  testWidgets('Home keeps settled figures when the wallet fails', (tester) async {
    final fixture = InvestorFixture()
      ..statementJourney = true
      ..intercept = (request) async => request.url.path == '/api/v1/me/wallet'
          ? http.Response('{"code":"unavailable"}', 503)
          : null;
    await start(tester, fixture);
    expectMetric(tester, 'Posted profit / loss', r'-$1.01', count: 1);
    expectMetric(tester, 'Posted capital', r'$50.00', count: 1);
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
    expect(find.text('Posted capital'), findsNothing);
  });
  testWidgets('unverified Home omits money command shortcuts',(tester)async{
    final fixture=InvestorFixture(verified:false);
    await start(tester,fixture);
    expect(find.text('Add funds'),findsNothing);
    expect(find.text('Withdraw'),findsNothing);
    expect(find.text('Open wallet'),findsOneWidget);
    expect(fixture.postedKeys,isEmpty);
  });
  HomeAction action(AccessState a,{PortfolioData? portfolio,PostedReturnsSummary? returns,
      String? id='account',bool demo=false})=>chooseHomeAction(access:a,accountId:id,
        portfolio:portfolio,returns:returns,demo:demo);
  test('ten Home personas follow identity and verification precedence',(){
    final live=holdings(status:'live'),completed=holdings(status:'completed');
    expect(action(account('not_submitted'),portfolio:live),HomeAction.startVerification);
    expect(action(account('draft'),portfolio:live),HomeAction.resumeVerification);
    expect(action(account('under_review'),portfolio:live),HomeAction.reviewStatus);
    expect(action(account('returned'),portfolio:live),HomeAction.corrections);
    expect(action(account('approved'),portfolio:holdings()),HomeAction.explore);
    expect(action(account('approved'),portfolio:live,returns:posted()),HomeAction.active);
    expect(action(account('approved'),portfolio:completed,returns:posted()),HomeAction.posted);
    expect(action(account('approved',equity:true),portfolio:live),HomeAction.active);
    expect(action(account('returned',status:'suspended'),portfolio:live),HomeAction.restricted);
    expect(action(account('approved'),portfolio:live,demo:true),HomeAction.demo);
  });
  test('unknown or partial financial data never implies empty account or posted payment',(){
    final approved=account('approved');
    expect(action(approved),HomeAction.investments);
    expect(action(approved,portfolio:holdings(more:true)),HomeAction.investments);
    expect(action(approved,portfolio:holdings(status:'completed')),HomeAction.investments);
    expect(action(approved,id:'other',portfolio:holdings(status:'live'),demo:true),HomeAction.refresh);
    expect(action(const AccessLoading()),HomeAction.refresh);
    expect(action(const AccessUnavailable()),HomeAction.refresh);
    expect(action(account('approved',status:'suspended'),demo:true),HomeAction.restricted);
  });
  test('recorded stage labels never imply an external bank transfer',(){
    const copy=InvestorStrings();
    expect(copy.homeStage(0),'Funding open');
    expect(copy.homeStage(5),'Goods sold');
    expect(copy.homeStage(6),'Settled');
    expect(copy.homeStage(7),'Stage 7');
    expect(copy.homeOperationalScope,'Follow your shipments.');
  });
}
