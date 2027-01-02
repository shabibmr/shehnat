import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/app.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_access_repository.dart';
import 'package:shehnat_deal_broker/features/planning/presentation/plan_review_page.dart';
import 'package:shehnat_deal_broker/features/planning/presentation/shipment_plan_editor.dart';
import 'package:shehnat_deal_broker/features/listings/presentation/listing_detail_page.dart';
import 'listing_plan_test.dart' as fixture;

void main(){
  testWidgets('approved draft editor saves exact revision and opens receipt-bound review',(tester)async{
    tester.view.physicalSize=const Size(1000,5000);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final id=fixture.a,other=fixture.b,root='/api/v1/me/listings/${fixture.a}';
    final original=fixture.plan([fixture.shipment(0)]).toJson();
    var writes=0,submissions=0;
    Map<String,dynamic> listing()=>{'id':id,'listing_number':'SYNTHETIC-1','status':submissions==0?'draft':'in_review','version':2+writes+submissions,'current_revision':1+writes};
    Map<String,dynamic> detail()=>{'listing':listing(),'plan':{
      'id':other,'revision':1+writes,'name':original['name'],'category_id':id,'origin_country_id':id,'destination_country_id':other,
      'manager_capital_pct':'20.0000','investor_profit_pct':'40.0000','minimum_investment_cents':'1000',
      'financial_rule_version_id':id,'funding_target_cents':'105000','expected_sale_cents':'150000','cycle_days':10,
      'terms_snapshot':{'source':'manager_draft','planVersion':1}},
      'parties':[{'role_code':'manager'},{'role_code':'buyer','counterparty_name':'Synthetic buyer','country_id':other}],
      'shipments':[{'name':'Synthetic shipment','planned_start_days':0,'expected_goods_cost_cents':'100000',
        'expected_sale_cents':'150000','items':[{'description':'Goods','quantity':'1.25','unit':'kg'}],
        'steps':[for(var i=1;i<=5;i++){'name':'Step $i','sequence_no':i,'owner_kind':'manager','planned_duration_days':2,
          'planned_cost_cents':'1000','verification_required':true,'stage_no':i,'requirements':[]}]}],
      'evidence':[]};
    final lease=SessionLease(()async=>'synthetic');
    final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
      final path=request.url.path;
      Map<String,dynamic> result;
      if(request.method=='PUT'){
        expect(path,'$root/plan');expect(writes,0);
        final sent=jsonDecode(request.body) as Map<String,dynamic>;
        expect(((sent['shipments'] as List).first as Map)['items'],[{'description':'Synthetic dates · A','quantity':'1.25','unit':'Synthetic crate','productId':other}]);
        ((sent['shipments'] as List).first as Map)['items']=((original['shipments'] as List).first as Map)['items'];
        expect(sent.remove('loadingPortId'),other);
        expect(sent,{...original,'version':2});
        writes++;
        result={'id':id,'version':3,'revision':2,'totals':{'target':'105000','sale':'150000','cycle':10,'gross':'45000'}};
      }else if(request.method=='POST'){
        expect(path,'$root/submit');expect(writes,1);expect(submissions,0);
        expect(jsonDecode(request.body),{'version':3});
        submissions++;
        result={'status':'in_review','version':4,'approvalRequestId':other,'approvalPendingIntegration':false};
      }else{
        expect(request.method,'GET');
        result=switch(path){
          '/api/v1/me'=>{'accountType':'customer','id':'a','partyId':'p','permissions':['listing.create']},
          '/api/v1/me/party'=>{'id':'p','status':'active','kyc_status':'approved'},
          '/api/v1/me/manager-profile'=>{'role':'active','profile':{'trading_name':'Synthetic'}},
          '/api/v1/me/applications'=>{'items':[]},
          '/api/v1/me/listings'=>{'items':[listing()]},
          '/api/v1/meta/countries'=>{'items':[{'id':id,'name':'Origin'},{'id':other,'name':'Destination'}]},
          '/api/v1/meta/categories'=>{'items':[{'id':id,'name':'Trade'}]},
          '/api/v1/meta/listing-units'=>{'items':['Synthetic crate']},
          '/api/v1/meta/listing-ports'=>{'items':[{'id':other,'name':'Synthetic port','code':'INSYN'}]},
          '/api/v1/meta/listing-products'=>{'items':[{'id':other,'name':'Synthetic dates','grade':'A','unit':'carton'}],'hasMore':false},
          '/api/v1/meta/listing-options'=>{'rules':[{'id':id,'code':'listing_settlement','revision':1,'status':'approved'}],
            'stages':[for(var i=1;i<=5;i++){'stage_no':i,'code':'step$i','name':'Stage $i'}]},
          _ when path==root=>detail(),
          _=>throw StateError('Unexpected path $path'),
        };
      }
      return http.Response(jsonEncode(result),200);
    }));
    addTearDown(api.invalidate);
    final repo=BrokerAccessRepository(api);
    await tester.pumpWidget(DealBrokerApp(repository:repo,profileRepository:repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My listings'));await tester.pumpAndSettle();
    await tester.tap(find.text('Edit draft'));await tester.pumpAndSettle();
    expect(find.byType(ListingDetailPage),findsOneWidget);
    await tester.tap(find.text('Continue to shipment plan'));await tester.pumpAndSettle();
    expect(find.byType(ShipmentPlanEditor),findsOneWidget);
    final pick=find.text('Pick from product list');
    await tester.scrollUntilVisible(pick,500,scrollable:find.byType(Scrollable).first);
    await tester.tap(pick);await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic dates · A'));await tester.pumpAndSettle();
    expect(find.text('Linked to the product list'),findsOneWidget);
    // The picked product filled the unit; the unit list replaces it.
    final unit=find.text('Pick a unit');
    await tester.scrollUntilVisible(unit,300,scrollable:find.byType(Scrollable).first);
    await tester.tap(unit);await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic crate'));await tester.pumpAndSettle();
    // The loading port list comes first on the page.
    final port=find.text('Not set').first;
    await tester.scrollUntilVisible(port,-500,scrollable:find.byType(Scrollable).first);
    await tester.tap(port);await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic port (INSYN)').last);await tester.pumpAndSettle();
    final save=find.text('Save complete plan');
    await tester.scrollUntilVisible(save,500,scrollable:find.byType(Scrollable).first);
    await tester.tap(save);await tester.pumpAndSettle();
    expect(writes,1);
    final review=tester.widget<PlanReviewPage>(find.byType(PlanReviewPage));
    expect(review.saved.version,3);expect(review.saved.revision,2);
    expect(review.repository.allowSubmit,isTrue);expect(review.repository.allowUpload,isFalse);
    expect(find.text('Review listing plan'),findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));await tester.pumpAndSettle();
    await tester.tap(find.text('Submit for review'));await tester.pumpAndSettle();
    expect(submissions,1);
    expect(find.byType(ListingDetailPage),findsOneWidget);
    expect(writes,1);
  });
}
