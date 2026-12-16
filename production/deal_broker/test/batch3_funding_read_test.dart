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
import 'package:shehnat_deal_broker/features/funding/data/funding_repository.dart';
import 'package:shehnat_deal_broker/features/funding/data/secure_deposit_store.dart';
import 'package:shehnat_deal_broker/features/funding/domain/funding.dart';
import 'package:shehnat_deal_broker/features/funding/presentation/listing_funding_page.dart';

const id='11111111-1111-1111-1111-111111111111',other='22222222-2222-2222-2222-222222222222',third='33333333-3333-3333-3333-333333333333';
const root='/api/v1/me/listings/$id';
class SyntheticStorage implements DepositRecordStorage{
 final records=<String,String>{};
 bool dropWrite=false,wrongReceipt=false;
 @override Future<String?> read(String key)async=>records[key];
 @override Future<void> write(String key,String value)async{
   if(dropWrite)return;
   final j=jsonDecode(value) as Map;
   if(wrongReceipt&&j['status']=='confirmed'){j['receipt']['journalId']=third;value=jsonEncode(j);}
   records[key]=value;
 }
}
DepositIntent intent({String actor=id,String listing=other,String key='original'})=>DepositIntent(actorId:actor,listingId:listing,approvedVersionId:third,version:2,amountCents:'21000',key:key);
DepositReceipt receipt({String journal=other})=>DepositReceipt.fromJson({'contributionId':id,'journalId':journal,'replayed':false});
FundingJson listing()=>{'id':id,'listing_number':'SYNTHETIC-1','status':'approved','version':2,'current_revision':1,'approved_version_id':other};
FundingJson answer(String path,{bool waived=false})=>switch(path){
 '/api/v1/me'=>{'id':id,'accountType':'customer','partyId':other,'permissions':['listing.create']},
 '/api/v1/me/party'=>{'id':other,'status':'active','kyc_status':'approved'},
 '/api/v1/me/manager-profile'=>{'role':'active','profile':{'trading_name':'Synthetic'}},
 '/api/v1/me/listings'=>{'items':[listing()]},
 '/api/v1/me/applications'=>{'items':[]},
 root=>{'listing':listing(),'plan':{'id':other,'funding_target_cents':'105000'},'shipments':[]},
 '$root/lifecycle'=>{'id':id,'version':2,'status':'approved','depositDeadline':'2099-01-01T00:00:00Z'},
 '/api/v1/listings/$id/funding'=>{'id':id,'status':'approved','target_cents':'105000','raised_cents':'0','remaining_cents':'105000','manager_deposit_cents':waived?'0':'21000','deposit_waived':waived,'stand_in_cents':waived?'21000':null},
 '/api/v1/me/wallet'=>{'currency':'USD','walletBalanceCents':'30000','withdrawalRestricted':false,'financialExecutionEnabled':false},
 _=>throw StateError('Unexpected path $path'),
};
void main(){
 for(final mode in ['normal','waiver','wrong target','wrong identity','wrong waiver','stale listing','revoked session','revoked manager','unprovisioned wallet']){
   test('exact funding disclosure: $mode',()async{
     final lease=SessionLease(()async=>'synthetic');
     var details=0,profiles=0;
     final api=BrokerApiClient('https://example.test',lease,MockClient((req)async{
       expect(req.method,'GET');
       final path=req.url.path;
       if(path=='/api/v1/me/wallet'&&mode=='unprovisioned wallet')return http.Response('{}',409);
       final value=answer(path,waived:mode=='waiver');
       if(path==root){
         details++;
         if(mode=='stale listing'&&details==2){value['listing']['version']=3;}
       }
       if(path=='/api/v1/me/manager-profile'){
         profiles++;
         if(mode=='revoked manager'&&profiles==2){value['role']='suspended';}
       }
       if(path.endsWith('/funding')){
         if(mode=='wrong target'){value['target_cents']='105001';value['remaining_cents']='105001';}
         if(mode=='wrong identity'){value['id']=other;}
         if(mode=='wrong waiver'){value['deposit_waived']=true;}
         if(mode=='revoked session'){lease.revoke();}
       }
       return http.Response(jsonEncode(value),200);
     }));
     addTearDown(api.invalidate);
     final store=SyntheticStorage(),repo=FundingRepository(api,(_,_,{idempotencyKey})async=>throw StateError('No mutation'),
       actorId:id,store:SecureDepositIntentStore(store),newKey:secureDepositKey);
     if(const ['normal','waiver','unprovisioned wallet'].contains(mode)){
       final s=await repo.load(id);
       expect(s.progress.deposit,BigInt.from(mode=='waiver'?0:21000));
       expect(s.progress.waived,mode=='waiver');
       expect(s.canDeposit(DateTime.utc(2026)),isFalse);
       expect(s.wallet==null,mode=='unprovisioned wallet');
     }else{
       await expectLater(repo.load(id),throwsA(anything));
     }
     expect(store.records,isEmpty);
   });
 }
 test('deposit reservation survives store recreation and serializes concurrent callers',()async{
   final storage=SyntheticStorage(),a=SecureDepositIntentStore(storage),b=SecureDepositIntentStore(storage);
   final values=await Future.wait([a.reserve(intent()),b.reserve(intent(key:'second'))]);
   expect(values.map((v)=>v.key).toSet(),{'original'});
   expect((await SecureDepositIntentStore(storage).pending(id,other))?.key,'original');
 });
 test('deposit records isolated by actor and listing',()async{
   final storage=SyntheticStorage(),store=SecureDepositIntentStore(storage);
   await store.reserve(intent());
   expect(await store.pending(other,other),isNull);
   expect(await store.pending(id,third),isNull);
   await store.reserve(intent(actor:other));
   expect(storage.records.length,2);
 });
 test('confirmed receipt survives store recreation and forbids new reservation',()async{
   final storage=SyntheticStorage(),store=SecureDepositIntentStore(storage);
   final i=await store.reserve(intent());
   await store.confirm(i,receipt());
   final recreated=SecureDepositIntentStore(storage);
   expect(await recreated.pending(id,other),isNull);
   expect((await recreated.confirmed(id,other))?.receipt.journalId,other);
   await expectLater(recreated.reserve(intent(key:'second')),throwsStateError);
   await recreated.confirm(i,receipt());
   await expectLater(recreated.confirm(i,receipt(journal:third)),throwsStateError);
 });
 test('dropped reservation fails closed',()async{
   final storage=SyntheticStorage()..dropWrite=true;
   final store=SecureDepositIntentStore(storage);
   await expectLater(store.reserve(intent()),throwsStateError);
 });
 test('dropped confirmation preserves pending intent',()async{
   final storage=SyntheticStorage(),store=SecureDepositIntentStore(storage);
   final i=await store.reserve(intent());
   storage.dropWrite=true;
   await expectLater(store.confirm(i,receipt()),throwsStateError);
   expect((await store.pending(id,other))?.key,'original');
 });
 test('altered persisted receipt rejected',()async{
   final storage=SyntheticStorage(),store=SecureDepositIntentStore(storage);
   final i=await store.reserve(intent());
   storage.wrongReceipt=true;
   await expectLater(store.confirm(i,receipt()),throwsStateError);
 });
 test('corrupt or cross-actor record cannot be replaced',()async{
   final storage=SyntheticStorage(),store=SecureDepositIntentStore(storage);
   await store.reserve(intent());
   final key=storage.records.keys.single;
   storage.records[key]=jsonEncode({'status':'pending','intent':encodeDeposit(intent(actor:other))});
   await expectLater(store.reserve(intent()),throwsStateError);
   storage.records[key]='invalid';
   await expectLater(store.reserve(intent()),throwsFormatException);
 });
 testWidgets('approved funding route displays server deposit without payment controls',(tester)async{
   tester.view.physicalSize=const Size(400,1600);
   tester.view.devicePixelRatio=1;
   addTearDown(tester.view.resetPhysicalSize);
   addTearDown(tester.view.resetDevicePixelRatio);
   final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((req)async{
     expect(req.method,'GET');
     return http.Response(jsonEncode(answer(req.url.path)),200);
   }));
   addTearDown(api.invalidate);
   final access=BrokerAccessRepository(api);
   await tester.pumpWidget(DealBrokerApp(repository:access,profileRepository:access));
   await tester.pumpAndSettle();
   // Navigate using the approved workspace's router, not an unauthenticated link.
   final context=tester.element(find.text('My listings'));
   final router=GoRouter.of(context);
   router.push('/listings/$id/funding');
   await tester.pumpAndSettle();
   expect(find.byType(ListingFundingPage),findsOneWidget);
   expect(find.text('Read-only funding. Deposit execution is not enabled.'),findsOneWidget);
   expect(find.text('Required manager deposit'),findsOneWidget);
   expect(find.text('Pay required deposit'),findsNothing);
   await tester.pumpWidget(const SizedBox.shrink());
 });
}
