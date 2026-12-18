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
const evidence='66666666-6666-6666-6666-666666666666';
const receiptId='88888888-8888-8888-8888-888888888888';
const saleId='77777777-7777-7777-7777-777777777777';
const revision='55555555-5555-5555-5555-555555555555';
class ForbiddenStorage implements SalesRecordStorage{
  @override Future<String?> read(String key)async=>throw StateError('Storage disabled');
  @override Future<void> write(String key,String value)async=>throw StateError('Storage disabled');
}
class Fixture{
  bool active=true,wrongOwner=false,revokeOnRead=false,changedSource=false,duplicateSource=false;
  int financialReads=0,evidenceReads=0;
  bool withEvidence=false,revokeOnEvidence=false,changeOnEvidence=false,receiptVisible=true;
  final lease=SessionLease(()async=>'synthetic');
  int evidenceStatus=200;
  String evidenceMime='application/pdf';
  List<int> evidenceBytes=[37,80,68,70,45,49];
  late final repo=SalesRepository(BrokerApiClient('https://example.test',lease,MockClient((request)async{
    expect(request.method,'GET');
    if(request.url.path=='/api/v1/shipments/$shipment/sale-evidence/$evidence'){
      evidenceReads++;
      expect(request.headers['authorization'],'Bearer synthetic');
      if(revokeOnEvidence)active=false;
      if(changeOnEvidence)withEvidence=false;
      return http.Response.bytes(evidenceBytes,evidenceStatus,headers:{'content-type':evidenceMime});
    }
    final Object body=switch(request.url.path){
      '/api/v1/me'=>{'id':actor,'accountType':'customer','partyId':party},
      '/api/v1/me/party'=>{'id':party,'status':'active','kyc_status':'approved'},
      '/api/v1/me/manager-profile'=>{'role':active?'active':'suspended','profile':{}},
      '/api/v1/me/listings/$listing'=>{'listing':{'id':listing,'manager_party_id':wrongOwner?actor:party,'approved_version_id':revision},'plan':{'id':revision},'shipments':[{'id':shipment}]},
      '/api/v1/shipments/$shipment/sales'=>sale(),
      '/api/v1/sales/$saleId/receipts'=>{'items':receiptVisible?[receiptRow()]:[],'hasMore':false},
      '/api/v1/listings/$listing/proceeds-utilizations'=>sources(int.parse(request.url.queryParameters['offset']!),changed:changedSource,duplicate:duplicateSource),
      _=>throw StateError('Unexpected read'),
    };
    return http.Response(jsonEncode(body),200);
  })),post:(_,_,{idempotencyKey})async=>throw StateError('Writes disabled'),patch:(_,_)async=>throw StateError('Writes disabled'),actorId:actor,store:SecureSalesIntentStore(ForbiddenStorage()),newKey:()=>throw StateError('Key disabled'));
  SalesJson sale(){
    financialReads++;
    if(revokeOnRead){active=false;}
    return {'shipmentId':shipment,'operationalStage':null,'executionEnabled':false,'collection':{'collectionClosed':false},'sale':withEvidence?{'id':saleId,'status':'confirmed','version':1,'invoiceReference':'INV','invoiceDate':'2026-01-01','evidenceVersionId':evidence,'invoiceAmountCents':'100','expectedSaleCents':'100','receivedCents':'0','approvedShortfallCents':'0','outstandingCents':'100','collectionStatus':'open'}:null};
  }
}
SalesJson receiptRow()=>{'id':receiptId,'status':'pending','version':1,'amount_cents':'100','posted_receipt_id':null,'evidence_version_id':evidence};
SalesJson page(int offset,{bool changed=false,bool duplicate=false})=>{'hasMore':offset==0,'items':List.generate(offset==0?100:1,(i)=>{'id':'00000000-0000-0000-0000-${(offset==0?i:duplicate?0:100).toString().padLeft(12,'0')}','version':changed&&i==0?2:1,'amount_cents':'100'})};
SalesJson sources(int offset,{bool changed=false,bool duplicate=false})=>{'listingId':listing,'receivedCents':'10100','reservedCents':'0','consumedCents':'0','availableCents':'10100','reconciliationStatus':'matched','executionEnabled':false,'hasMore':false,'items':[],'receiptsHasMore':offset==0,'receipts':List.generate(offset==0?100:1,(i)=>{'id':'00000000-0000-0000-0000-${(offset==0?i:duplicate?0:100).toString().padLeft(12,'0')}','shipment_id':shipment,'amount_cents':'100','reserved_cents':changed&&offset==0&&i==0?'1':'0','consumed_cents':'0','available_cents':changed&&offset==0&&i==0?'99':'100'})};
void main(){
  test('read-only evidence verifies exact invoice version without writes or storage',()async{
    final f=Fixture()..withEvidence=true;
    final snapshot=await f.repo.load(shipment);
    await f.repo.verifyEvidence(listing,snapshot);
    expect(f.evidenceReads,1);
  });
  test('receipt evidence must remain on actor-visible receipt page',()async{
    final f=Fixture()..withEvidence=true;
    final snapshot=await f.repo.load(shipment),receipt=ReceiptRecord.fromJson(receiptRow());
    await f.repo.verifyEvidence(listing,snapshot,receipt:receipt);
    expect(f.evidenceReads,1);
    f.receiptVisible=false;
    await expectLater(f.repo.verifyEvidence(listing,snapshot,receipt:receipt),throwsStateError);
    expect(f.evidenceReads,1);
  });
  test('evidence denies wrong listing owner before binary read',()async{
    final f=Fixture()..withEvidence=true;
    final snapshot=await f.repo.load(shipment);
    f.wrongOwner=true;
    await expectLater(f.repo.verifyEvidence(listing,snapshot),throwsStateError);
    expect(f.evidenceReads,0);
  });
  test('evidence denies a changed invoice before binary read',()async{
    final f=Fixture()..withEvidence=true;
    final snapshot=await f.repo.load(shipment);
    f.withEvidence=false;
    await expectLater(f.repo.verifyEvidence(listing,snapshot),throwsStateError);
    expect(f.evidenceReads,0);
  });
  test('evidence rejects corrupt or non-evidence responses and server refusal',()async{
    final f=Fixture()..withEvidence=true;
    final snapshot=await f.repo.load(shipment);
    f.evidenceBytes=[1,2,3];
    await expectLater(f.repo.verifyEvidence(listing,snapshot),throwsA(isA<ApiFailure>()));
    f.evidenceBytes=[37,80,68,70,45];
    f.evidenceMime='text/html';
    await expectLater(f.repo.verifyEvidence(listing,snapshot),throwsA(isA<ApiFailure>()));
    f.evidenceMime='application/pdf';f.evidenceStatus=404;
    await expectLater(f.repo.verifyEvidence(listing,snapshot),throwsA(isA<ApiFailure>()));
  });
  test('evidence cannot confirm after manager revocation or invoice change',()async{
    final f=Fixture()..withEvidence=true..revokeOnEvidence=true;
    await expectLater(f.repo.verifyEvidence(listing,await f.repo.load(shipment)),throwsStateError);
    final g=Fixture()..withEvidence=true..changeOnEvidence=true;
    await expectLater(g.repo.verifyEvidence(listing,await g.repo.load(shipment)),throwsStateError);
  });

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
