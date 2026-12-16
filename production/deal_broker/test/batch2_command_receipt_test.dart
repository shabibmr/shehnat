import 'dart:convert';
import 'dart:typed_data';
import 'package:shehnat_deal_broker/features/listings/data/listings_repository.dart';
import 'listing_plan_test.dart' as fixtures;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/planning/data/planning_repository.dart';
import 'package:shehnat_deal_broker/features/planning/domain/listing_plan.dart';
import 'package:shehnat_deal_broker/features/approvals/data/listing_review_repository.dart';
import 'package:shehnat_deal_broker/features/approvals/domain/listing_review.dart';

const id='11111111-1111-1111-1111-111111111111';
const approval='22222222-2222-2222-2222-222222222222';
const root='/api/v1/me/listings/$id';
Map<String,dynamic> draft(int version)=>{'listing':{'id':id,'status':'draft','version':version,'current_revision':1},
  'plan':{'revision':1,'funding_target_cents':'105000','expected_sale_cents':'150000','cycle_days':10}};
Map<String,dynamic> lifecycle(String status,int version)=>{'id':id,'status':status,'version':version,'revision':1,'depositDeadline':null,'hasMore':false,'items':[]};
Map<String,dynamic> reviewDetail(String status,int version)=>{'listing':{'id':id,'status':status,'version':version,'current_revision':1}};
Map<String,dynamic> account(String path)=>switch(path){
  '/api/v1/me'=>{'accountType':'customer','id':'user','partyId':'party','permissions':['listing.create']},
  '/api/v1/me/party'=>{'id':'party','status':'active','kyc_status':'approved'},
  '/api/v1/me/manager-profile'=>{'role':'active','profile':{}},
  _=>throw StateError('Unexpected path $path'),
};
http.Response json(Map<String,dynamic> value)=>http.Response(jsonEncode(value),200);
void main(){
  test('saved draft read binds exact version and rejects inconsistent revision',(){
    final d=draft(2),saved=SavedPlan.fromDetail(id,d);
    expect(saved.version,2);expect(saved.revision,1);expect(saved.totals.gross,BigInt.from(45000));
    (d['plan'] as Map)['revision']=2;
    expect(()=>SavedPlan.fromDetail(id,d),throwsStateError);
  });
  for(final mode in ['success','wrong receipt','lost response','stale version','revoked session']){
    test('submission: $mode',() async{
      final lease=SessionLease(()async=>'synthetic');
      var posts=0,reads=0;
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        if(request.method=='GET'){
          if(request.url.path==root){reads++;return json(draft(mode=='stale version'?3:2));}
          return json(account(request.url.path));
        }
        expect(request.method,'POST');expect(request.url.path,'$root/submit');
        expect(jsonDecode(request.body),{'version':2});posts++;
        if(mode=='lost response')throw StateError('Response lost');
        if(mode=='revoked session')lease.revoke();
        return json({'status':'in_review','version':mode=='wrong receipt'?4:3,'approvalRequestId':approval,'approvalPendingIntegration':false});
      }));
      addTearDown(api.invalidate);
      final repo=PlanningRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b));
      final saved=SavedPlan.fromDetail(id,draft(2));
      if(mode=='success'){
        expect((await repo.submit(saved))['approvalRequestId'],approval);
      }else{
        await expectLater(repo.submit(saved),throwsA(anything));
      }
      expect(posts,mode=='stale version'?0:1);
      expect(reads,1);
    });
  }
  for(final mode in ['success','wrong identity','lost response','stale version']){
    test('returned listing reopen: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      var posts=0,reads=0;
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        final path=request.url.path;
        if(request.method=='POST'){
          expect(path,'$root/reopen');expect(jsonDecode(request.body),{'version':2});posts++;
          if(mode=='lost response')throw StateError('Response lost');
          return json({'id':mode=='wrong identity'?approval:id,'status':'draft','version':3});
        }
        final status=posts==0?'returned':'draft';
        final version=posts==0?(mode=='stale version'?3:2):3;
        if(path=='$root/lifecycle'){reads++;return json(lifecycle(status,version));}
        if(path=='$root/terms-offers')return json({'items':[]});
        if(path==root)return json(reviewDetail(status,version));
        return json(account(path));
      }));
      addTearDown(api.invalidate);
      final repo=ListingReviewRepository(api,(p,b)=>api.post(p,b));
      final reviewed=ReviewSnapshot(ListingLifecycle.fromJson(lifecycle('returned',2)),[],reviewDetail('returned',2));
      if(mode=='success'){
        expect((await repo.reopen(reviewed)).lifecycle.status,'draft');
      }else{
        await expectLater(repo.reopen(reviewed),throwsA(anything));
      }
      expect(posts,mode=='stale version'?0:1);
      expect(reads,mode=='success'?2:1);
    });
  }
  for(final mode in ['success','wrong revision','wrong identity','wrong totals','lost response','stale version','revoked session']){
    test('plan save: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      var writes=0,reads=0;
      final plan=fixtures.plan([fixtures.shipment(0)]);
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        if(request.method=='GET'){
          if(request.url.path==root){
            reads++;
            if(writes==0){
              return json({'listing':{'id':id,'status':'draft','version':mode=='stale version'?2:1,'current_revision':0},'plan':null});
            }
            return json(draft(2));
          }
          return json(account(request.url.path));
        }
        expect(request.method,'PUT');expect(request.url.path,'$root/plan');
        expect(jsonDecode(request.body),plan.toJson());writes++;
        if(mode=='lost response')throw StateError('Response lost');
        if(mode=='revoked session')lease.revoke();
        return json({'id':mode=='wrong identity'?approval:id,'version':2,'revision':mode=='wrong revision'?2:1,
          'totals':{'target':'105000','sale':mode=='wrong totals'?'150001':'150000','cycle':10,'gross':mode=='wrong totals'?'45001':'45000'}});
      }));
      addTearDown(api.invalidate);
      final repo=PlanningRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b));
      if(mode=='success'){
        expect((await repo.save(id,plan)).revision,1);
      }else{
        await expectLater(repo.save(id,plan),throwsA(anything));
      }
      expect(writes,mode=='stale version'?0:1);
      expect(reads,mode=='success'?2:1);
    });
  }
  for(final mode in ['accept','decline','wrong version','wrong revision id','lost response','stale offer','revoked session']){
    test('revised terms: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      const offerId='33333333-3333-3333-3333-333333333333';
      const revisionId='44444444-4444-4444-4444-444444444444';
      final accept=mode!='decline';
      final expiry=DateTime.now().toUtc().add(const Duration(days:1)).toIso8601String();
      Map<String,dynamic> offer(String status,int version,String? decision)=>{'id':offerId,'revision':1,
        'listing_version':version,'listing_status':status,'manager_capital_pct':'20','investor_profit_pct':'40',
        'minimum_investment_cents':'1000','reason':'Synthetic terms','expires_at':expiry,'decision':decision,
        'accepted_version_id':decision=='accept'?revisionId:null};
      var posts=0,reads=0;
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        final path=request.url.path;
        if(request.method=='POST'){
          expect(path,'$root/terms-response');expect(jsonDecode(request.body),{'version':2,'offerId':offerId,'decision':accept?'accept':'decline'});posts++;
          if(mode=='lost response')throw StateError('Response lost');
          if(mode=='revoked session')lease.revoke();
          return json({'status':accept?'in_review':'returned','version':mode=='wrong version'?3:accept?5:3,
            if(accept)'listingVersionId':revisionId,if(accept)'approvalRequestId':approval});
        }
        final status=posts>0&&accept?'in_review':'returned';
        final version=posts==0?(mode=='stale offer'?3:2):accept?5:3;
        final revision=posts>0&&accept?2:1;
        if(path=='$root/lifecycle'){reads++;return json({...lifecycle(status,version),'revision':revision});}
        if(path=='$root/terms-offers')return json({'items':[offer(status,version,posts==0?null:accept?'accept':'decline')]});
        if(path==root){return json({'listing':{'id':id,'status':status,'version':version,'current_revision':revision},
          'plan':{'id':mode=='wrong revision id'?approval:revisionId,'revision':revision,
            'manager_capital_pct':'20','investor_profit_pct':'40','minimum_investment_cents':'1000','funding_target_cents':'105000'}});}
        return json(account(path));
      }));
      addTearDown(api.invalidate);
      final repo=ListingReviewRepository(api,(p,b)=>api.post(p,b));
      final terms=RevisedOffer.fromJson(offer('returned',2,null));
      final reviewed=ReviewSnapshot(ListingLifecycle.fromJson(lifecycle('returned',2)),[terms],{...reviewDetail('returned',2),'plan':{'revision':1,'manager_capital_pct':'20',
        'investor_profit_pct':'40','minimum_investment_cents':'1000','funding_target_cents':'105000'}});
      if(mode=='accept'||mode=='decline'){
        final result=await repo.respond(reviewed,terms,accept:accept);
        expect(result.lifecycle.version,accept?5:3);
        expect(result.lifecycle.revision,accept?2:1);
      }else{
        await expectLater(repo.respond(reviewed,terms,accept:accept),throwsA(anything));
      }
      expect(posts,mode=='stale offer'?0:1);
      expect(reads,mode=='accept'||mode=='decline'||mode=='wrong revision id'?2:1);
    });
  }
  test('reopen-only review repository blocks withdrawal and terms before network',()async{
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_)async{
      fail('Disabled command must not dispatch');
    }));
    addTearDown(api.invalidate);
    final repo=ListingReviewRepository(api,(p,b)=>api.post(p,b),allowTerms:false,allowWithdraw:false);
    final offer=RevisedOffer.fromJson({'id':approval,'revision':1,'listing_version':2,'listing_status':'returned',
      'manager_capital_pct':'20','investor_profit_pct':'40','minimum_investment_cents':'1000',
      'reason':'Synthetic','expires_at':'2099-01-01T00:00:00Z','decision':null});
    final reviewed=ReviewSnapshot(ListingLifecycle.fromJson(lifecycle('returned',2)),[offer],reviewDetail('returned',2));
    await expectLater(repo.respond(reviewed,offer,accept:true),throwsStateError);
    await expectLater(repo.withdraw(reviewed,'Synthetic'),throwsStateError);
  });
  test('atomic replacement refuses unsupported saved metadata',(){
    Map<String,dynamic> detail()=>{'plan':{'terms_snapshot':{'source':'manager_draft','planVersion':1}},
      'parties':[{'role_code':'manager'},{'role_code':'buyer'}],'shipments':[],'evidence':[]};
    expect(()=>requireEditablePlanShape(detail()),returnsNormally);
    final supplier=detail();(supplier['parties'] as List).add({'role_code':'supplier'});
    expect(()=>requireEditablePlanShape(supplier),throwsStateError);
    final accepted=detail();((accepted['plan'] as Map)['terms_snapshot'] as Map)['acceptedOfferId']=approval;
    expect(()=>requireEditablePlanShape(accepted),throwsStateError);
    final evidence=detail();(evidence['evidence'] as List).add({'purpose':'certificate'});
    expect(()=>requireEditablePlanShape(evidence),throwsStateError);
  });
  test('save-only planning refuses upload, submit and alternate listing writes before network',()async{
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_)async{
      fail('Disabled command must not dispatch');
    }));
    addTearDown(api.invalidate);
    final planner=PlanningRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b),allowUpload:false,allowSubmit:false);
    final listings=ListingsRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b),allowCreate:false,allowPlanSave:false);
    await expectLater(planner.uploadEvidence('synthetic.pdf',Uint8List.fromList([1])),throwsStateError);
    await expectLater(planner.submit(SavedPlan.fromDetail(id,draft(2))),throwsStateError);
    await expectLater(listings.createDraft(),throwsStateError);
  });
  for(final mode in ['success','wrong version','lost response','wrong reference','revoked session']){
    test('draft creation: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      var posts=0;
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        final path=request.url.path;
        if(request.method=='POST'){
          expect(path,'/api/v1/me/listings');expect(jsonDecode(request.body),{});posts++;
          if(mode=='lost response')throw StateError('Response lost');
          if(mode=='revoked session')lease.revoke();
          return json({'id':id,'listing_number':'SYNTHETIC-1','status':'draft','version':mode=='wrong version'?2:1});
        }
        if(path=='/api/v1/me/listings')return json({'items':[]});
        if(path==root){return json({'listing':{'id':id,'listing_number':mode=='wrong reference'?'OTHER':'SYNTHETIC-1',
          'status':'draft','version':1,'current_revision':0},'plan':null});}
        return json(account(path));
      }));
      addTearDown(api.invalidate);
      final repo=ListingsRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b));
      if(mode=='success'){
        expect((await repo.createDraft()).id,id);
        expect(repo.uncertainCreation,isNull);
      }else{
        await expectLater(repo.createDraft(),throwsA(anything));
        expect(repo.uncertainCreation,isNotNull);
        await expectLater(repo.createDraft(),throwsStateError);
      }
      expect(posts,1);
    });
  }
  for(final mode in ['clean','nonclean','wrong document id','wrong version id','lost response','revoked session','missing permission','bad filename','oversized']){
    test('generic evidence: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      var posts=0;
      final bytes=Uint8List.fromList([37,80,68,70,45,49,46,55]);
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        if(request.method=='POST'){
          expect(request.url.path,'/api/v1/me/documents');posts++;
          expect(jsonDecode(request.body),{'documentType':'listing_evidence','filename':'synthetic.pdf',
            'mimeType':'application/pdf','base64':base64Encode(bytes)});
          if(mode=='lost response')throw StateError('Response lost');
          if(mode=='revoked session')lease.revoke();
          return json({'documentId':mode=='wrong document id'?'bad':id,
            'documentVersionId':mode=='wrong version id'?'bad':approval,'scanStatus':mode=='nonclean'?'pending':'clean'});
        }
        final value=account(request.url.path);
        if(request.url.path=='/api/v1/me'&&mode!='missing permission'){
          value['permissions']=['listing.create','application.submit'];
        }
        return json(value);
      }));
      addTearDown(api.invalidate);
      final repo=PlanningRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b));
      final name=mode=='bad filename'?'../synthetic.pdf':'synthetic.pdf';
      final data=mode=='oversized'?Uint8List(5*1024*1024+1):bytes;
      if(mode=='clean'){
        expect(await repo.uploadEvidence(name,data),approval);
      }else{
        await expectLater(repo.uploadEvidence(name,data),throwsA(anything));
      }
      expect(posts,const ['missing permission','bad filename','oversized'].contains(mode)?0:1);
    });
  }
  for(final mode in ['deposit','waived','unavailable','wrong identity','wrong target','invalid waiver','changed revision','revoked session']){
    test('approved deposit disclosure: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      var reads=0,fundingReads=0;
      final api=BrokerApiClient('https://example.test',lease,MockClient((request)async{
        expect(request.method,'GET');
        final path=request.url.path;
        if(path=='$root/lifecycle'){
          reads++;
          return json(lifecycle('approved',mode=='changed revision'&&reads>1?4:3));
        }
        if(path=='$root/terms-offers')return json({'items':[]});
        if(path==root){return json({'listing':{'id':id,'status':'approved','version':3,'current_revision':1,'approved_version_id':approval},
          'plan':{'id':approval,'revision':1,'funding_target_cents':'105000'}});}
        expect(path,'/api/v1/listings/$id/funding');fundingReads++;
        if(mode=='unavailable')return http.Response('{}',404);
        if(mode=='revoked session')lease.revoke();
        return json({'id':mode=='wrong identity'?approval:id,'status':'approved',
          'target_cents':mode=='wrong target'?'105001':'105000',
          'manager_deposit_cents':mode=='waived'?'0':'21000',
          'deposit_waived':mode=='waived'||mode=='invalid waiver'});
      }));
      addTearDown(api.invalidate);
      final repo=ListingReviewRepository(api,(p,b)=>api.post(p,b),allowWithdraw:false);
      if(mode=='changed revision'||mode=='revoked session'){
        await expectLater(repo.load(id),throwsA(anything));
      }else{
        final result=await repo.load(id);
        if(mode=='deposit'||mode=='waived'){
          expect(result.approvedDeposit?.cents,mode=='waived'?'0':'21000');
          expect(result.approvedDeposit?.waived,mode=='waived');
        }else{
          expect(result.approvedDeposit,isNull);
        }
      }
      expect(fundingReads,1);
      expect(reads,mode=='revoked session'?1:2);
    });
  }
  test('read-only planning and review repositories refuse commands before network',()async{
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_)async{
      fail('Read-only command must not dispatch');
    }));
    addTearDown(api.invalidate);
    final planning=PlanningRepository(api,post:(p,b)=>api.post(p,b),put:(p,b)=>api.put(p,b),allowWrites:false);
    final reviews=ListingReviewRepository(api,(p,b)=>api.post(p,b),allowWrites:false);
    await expectLater(planning.submit(SavedPlan.fromDetail(id,draft(2))),throwsStateError);
    await expectLater(reviews.reopen(ReviewSnapshot(ListingLifecycle.fromJson(lifecycle('returned',2)),[],reviewDetail('returned',2))),throwsStateError);
  });
}
