import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/sales/data/sales_repository.dart';
import 'package:shehnat_deal_broker/features/sales/data/secure_sales_store.dart';
import 'package:shehnat_deal_broker/features/sales/domain/sales.dart';

const actor='11111111-1111-1111-1111-111111111111';
const party='22222222-2222-2222-2222-222222222222';
const listing='33333333-3333-3333-3333-333333333333';
const shipment='44444444-4444-4444-4444-444444444444';
const revision='55555555-5555-5555-5555-555555555555';
class ForbiddenStorage implements SalesRecordStorage{
  @override Future<String?> read(String key)async=>throw StateError('Storage disabled');
  @override Future<void> write(String key,String value)async=>throw StateError('Storage disabled');
}
class Fixture{
  bool active=true,wrongOwner=false,revokeOnRead=false,changedSource=false,duplicateSource=false;
  int financialReads=0;
  late final repo=SalesRepository(BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((request)async{
    expect(request.method,'GET');
    final Object body=switch(request.url.path){
      '/api/v1/me'=>{'id':actor,'accountType':'customer','partyId':party},
      '/api/v1/me/party'=>{'id':party,'status':'active','kyc_status':'approved'},
      '/api/v1/me/manager-profile'=>{'role':active?'active':'suspended','profile':{}},
      '/api/v1/me/listings/$listing'=>{'listing':{'id':listing,'manager_party_id':wrongOwner?actor:party,'approved_version_id':revision},'plan':{'id':revision},'shipments':[{'id':shipment}]},
      '/api/v1/shipments/$shipment/sales'=>sale(),
      '/api/v1/listings/$listing/proceeds-utilizations'=>sources(int.parse(request.url.queryParameters['offset']!),changed:changedSource,duplicate:duplicateSource),
      _=>throw StateError('Unexpected read'),
    };
    return http.Response(jsonEncode(body),200);
  })),post:(_,_,{idempotencyKey})async=>throw StateError('Writes disabled'),patch:(_,_)async=>throw StateError('Writes disabled'),actorId:actor,store:SecureSalesIntentStore(ForbiddenStorage()),newKey:()=>throw StateError('Key disabled'));
  SalesJson sale(){
    financialReads++;
    if(revokeOnRead){active=false;}
    return {'shipmentId':shipment,'operationalStage':null,'executionEnabled':false,'collection':{'collectionClosed':false},'sale':null};
  }
}
SalesJson page(int offset,{bool changed=false,bool duplicate=false})=>{'hasMore':offset==0,'items':List.generate(offset==0?100:1,(i)=>{'id':'00000000-0000-0000-0000-${(offset==0?i:duplicate?0:100).toString().padLeft(12,'0')}','version':changed&&i==0?2:1,'amount_cents':'100'})};
SalesJson sources(int offset,{bool changed=false,bool duplicate=false})=>{'listingId':listing,'receivedCents':'10100','reservedCents':'0','consumedCents':'0','availableCents':'10100','reconciliationStatus':'matched','executionEnabled':false,'hasMore':false,'items':[],'receiptsHasMore':offset==0,'receipts':List.generate(offset==0?100:1,(i)=>{'id':'00000000-0000-0000-0000-${(offset==0?i:duplicate?0:100).toString().padLeft(12,'0')}','shipment_id':shipment,'amount_cents':'100','reserved_cents':changed&&offset==0&&i==0?'1':'0','consumed_cents':'0','available_cents':changed&&offset==0&&i==0?'99':'100'})};
void main(){
  test('source receipts paginate independently of utilization history',()async{
    final f=Fixture(),base=await f.repo.proceeds(listing);
    expect(base.hasMore,isFalse);
    expect(base.receiptsHasMore,isTrue);
    final next=await f.repo.moreSources(listing,base,base.receipts);
    expect(validateSalesPage(next).length,1);
    expect(next['hasMore'],isFalse);
  });
  test('source receipt prefix drift and duplicate next page fail closed',()async{
    final f=Fixture(),base=await f.repo.proceeds(listing);
    f.changedSource=true;
    await expectLater(f.repo.moreSources(listing,base,base.receipts),throwsStateError);
    f.changedSource=false;f.duplicateSource=true;
    await expectLater(f.repo.moreSources(listing,base,base.receipts),throwsStateError);
  });
  test('source receipt arithmetic must match server row',(){
    final raw=sources(100);
    (raw['receipts'] as List).single['available_cents']='101';
    expect(()=>ProceedsSummary.fromJson(raw),throwsStateError);
  });
  test('suspended manager is denied before financial read',()async{
    final f=Fixture()..active=false;
    await expectLater(f.repo.load(shipment),throwsStateError);
    expect(f.financialReads,0);
  });
  test('manager revocation discards sales response',()async{
    final f=Fixture()..revokeOnRead=true;
    await expectLater(f.repo.load(shipment),throwsStateError);
  });
  test('approved revision bound to listing owner',()async{
    final f=Fixture();
    expect(await f.repo.approvedScope(listing,shipment),revision);
    f.wrongOwner=true;
    await expectLater(f.repo.approvedScope(listing,shipment),throwsStateError);
  });
  test('history detects same-total changed row',()async{
    final f=Fixture(),prefix=validateSalesPage(page(0));
    await expectLater(f.repo.moreHistory((offset)async=>page(offset,changed:true),prefix),throwsStateError);
  });
  test('history rejects repeated ids and accepts stable next page',()async{
    final f=Fixture(),prefix=validateSalesPage(page(0));
    await expectLater(f.repo.moreHistory((offset)async=>page(offset,duplicate:true),prefix),throwsStateError);
    expect(validateSalesPage(await f.repo.moreHistory((offset)async=>page(offset),prefix)).length,1);
  });
  test('collection closure change invalidates reviewed snapshot',(){
    final j={'shipmentId':shipment,'operationalStage':null,'executionEnabled':false,'collection':{'collectionClosed':false},'sale':null};
    expect(SaleSnapshot.fromJson(j).sameRead(SaleSnapshot.fromJson({...j,'collection':{'collectionClosed':true}})),isFalse);
  });
}
