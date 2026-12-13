import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/app.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_access_repository.dart';
import 'package:shehnat_deal_broker/features/expenses/presentation/shipment_expenses_page.dart';
import 'package:shehnat_deal_broker/features/sales/presentation/shipment_sales_page.dart';
import 'package:shehnat_deal_broker/features/settlement/presentation/settlement_pages.dart';

const actor='11111111-1111-1111-1111-111111111111';
const party='22222222-2222-2222-2222-222222222222';
const listing='33333333-3333-3333-3333-333333333333';
const shipment='44444444-4444-4444-4444-444444444444';
const revision='55555555-5555-5555-5555-555555555555';

class RuntimeFixture{
  bool wrongOwner=false;
  int financialReads=0;
  final lease=SessionLease(()async=>'synthetic');
  late final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
    expect(request.method,'GET');
    final path=request.url.path;
    final Object body=switch(path){
      '/api/v1/me'=>{'id':actor,'accountType':'customer','partyId':party,'permissions':['listing.create']},
      '/api/v1/me/party'=>{'id':party,'status':'active','kyc_status':'approved'},
      '/api/v1/me/manager-profile'=>{'role':'active','profile':{'trading_name':'Synthetic'}},
      '/api/v1/me/listings'=>{'items':[listingRow()]},
      '/api/v1/me/applications'=>{'items':[]},
      '/api/v1/me/listings/$listing'=>{'listing':listingRow(),'plan':{'id':revision,'funding_target_cents':'100'},'totals':{'calculated_target_cents':'100','calculated_sale_cents':'180'},'shipments':[{'id':shipment,'name':'Synthetic shipment','expected_goods_cost_cents':'100','expected_sale_cents':'180','steps':[]}]},
      '/api/v1/listings/$listing/funding'=>financial({'id':listing,'status':'live','target_cents':'100','raised_cents':'100'}),
      '/api/v1/shipments/$shipment/execution'=>financial({'shipmentId':shipment,'derivedStage':null,'planRevision':0,'steps':[]}),
      '/api/v1/shipments/$shipment/amendments'=>financial({'shipmentId':shipment,'planRevision':0,'effectivePlan':{'steps':[]},'hasMore':false,'incidentsHasMore':false}),
      '/api/v1/shipments/$shipment/expenses'=>financial({'items':[],'hasMore':false,'executionEnabled':false,'paidCents':'0'}),
      '/api/v1/shipments/$shipment/sales'=>financial({'shipmentId':shipment,'operationalStage':null,'executionEnabled':false,'collection':{'collectionClosed':false,'collectionStatus':'awaiting_sale'},'sale':null}),
      '/api/v1/listings/$listing/overrun-requests'=>financial({'listingId':listing,'originalTargetCents':'100','initialCapitalCents':'100','overrunCapitalCents':'0','totalNetCapitalCents':'100','expectedEscrowCents':'100','actualEscrowCents':'100','reconciliationStatus':'matched','hasMore':false,'items':[]}),
      '/api/v1/listings/$listing/proceeds-utilizations'=>financial({'listingId':listing,'receivedCents':'0','reservedCents':'0','consumedCents':'0','availableCents':'0','expectedEscrowCents':'100','actualEscrowCents':'100','capitalCommittedCents':'0','receiptsHasMore':false,'reconciliationStatus':'matched','hasMore':false,'executionEnabled':false,'items':[],'receipts':[]}),
      _=>throw StateError('Unexpected read: $path'),
    };
    return http.Response(jsonEncode(body),200);
  }));
  Map<String,dynamic> listingRow()=>{'id':listing,'listing_number':'SYNTHETIC-1','status':'live','version':2,'current_revision':1,'approved_version_id':revision,'manager_party_id':wrongOwner?actor:party,'name':'Synthetic listing'};
  Map<String,dynamic> financial(Map<String,dynamic> value){financialReads++;return value;}
  late final access=BrokerAccessRepository(api);
  Widget app()=>DealBrokerApp(repository:access,profileRepository:access);
}
Future<GoRouter> openWorkspace(WidgetTester tester,RuntimeFixture f)async{
  tester.view.physicalSize=const Size(600,1800);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(f.api.invalidate);
  await tester.pumpWidget(f.app());
  await tester.pumpAndSettle();
  return GoRouter.of(tester.element(find.text('My listings')));
}
void main(){
  testWidgets('approved completion route shows diagnostic budget without settlement authority',(tester)async{
    final f=RuntimeFixture(),router=await openWorkspace(tester,f);
    router.push('/listings/$listing/completion');
    await tester.pumpAndSettle();
    expect(find.byType(ListingCompletionPage),findsOneWidget);
    expect(find.text('Listing completion'),findsOneWidget);
    expect(find.text('Effective amended goods and step budget'),findsOneWidget);
    expect(find.text('Financial data unavailable'),findsNothing);
    await tester.scrollUntilVisible(find.text('Settlement proposal: Unavailable'),350,scrollable:find.byType(Scrollable).first);
    expect(find.text('Settlement proposal: Unavailable'),findsOneWidget);
    expect(find.text('No approved broker settlement statement API. No local allocation or PDF settlement statement.'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('approved expense route shows server budget with disabled proposals',(tester)async{
    final f=RuntimeFixture(),router=await openWorkspace(tester,f);
    router.push('/listings/$listing/shipments/$shipment/expenses');
    await tester.pumpAndSettle();
    expect(find.byType(ShipmentExpensesPage),findsOneWidget);
    expect(find.text('Read-only expenses. Commands are disabled.'),findsOneWidget);
    expect(find.text('Total planned'),findsOneWidget);
    expect(find.text('Effective amended budget'),findsOneWidget);
    expect(find.text('Paid vs effective budget'),findsOneWidget);
    final reads=f.financialReads;
    await tester.tap(find.text('New expense proposal'));
    await tester.pumpAndSettle();
    expect(f.financialReads,reads);
    expect(find.text('Submit proposal?'),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('approved sales route shows read-only proceeds without invoice dispatch',(tester)async{
    final f=RuntimeFixture(),router=await openWorkspace(tester,f);
    router.push('/listings/$listing/shipments/$shipment/sales');
    await tester.pumpAndSettle();
    expect(find.byType(ShipmentSalesPage),findsOneWidget);
    expect(find.text('Read-only sales. Commands are disabled.'),findsOneWidget);
    expect(find.text('Listing proceeds'),findsOneWidget);
    await tester.tap(find.text('Record invoice'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm submission'),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('financial history opens from approved workspace',(tester)async{
    final f=RuntimeFixture();
    await openWorkspace(tester,f);
    await tester.tap(find.text('Financial history'));
    await tester.pumpAndSettle();
    expect(find.byType(SettlementHistoryPage),findsOneWidget);
    expect(find.text('Listing financial history'),findsOneWidget);
    expect(find.text('Synthetic listing'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('wrong listing owner denies expense and sales routes before financial read',(tester)async{
    final f=RuntimeFixture()..wrongOwner=true;
    final router=await openWorkspace(tester,f);
    router.push('/listings/$listing/shipments/$shipment/expenses');
    await tester.pumpAndSettle();
    expect(find.text('Expenses unavailable'),findsOneWidget);
    router.pop();await tester.pumpAndSettle();
    router.push('/listings/$listing/shipments/$shipment/sales');
    await tester.pumpAndSettle();
    expect(find.text('Sales unavailable'),findsOneWidget);
    expect(f.financialReads,0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('revoked lease and replaced repository remove financial visibility',(tester)async{
    final f=RuntimeFixture(),router=await openWorkspace(tester,f);
    router.push('/listings/$listing/shipments/$shipment/expenses');
    await tester.pumpAndSettle();
    expect(find.text('Total planned'),findsOneWidget);
    f.lease.revoke();
    final other=RuntimeFixture();
    addTearDown(other.api.invalidate);
    await tester.pumpWidget(other.app());
    await tester.pumpAndSettle();
    expect(find.text('Total planned'),findsNothing);
    expect(find.text('Deal Broker access unavailable'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
