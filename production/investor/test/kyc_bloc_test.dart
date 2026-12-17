import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_repository.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_data.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_bloc.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_event.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_state.dart';
import 'package:shehnat_investor/models/records.dart';
import 'kyc_data_test.dart' as fixture;

class FakeKycRepository extends KycRepository {
 FakeKycRepository():super(InvestorApi(ApiClient(baseUrl:'https://example.invalid')));
 int submits=0;
 int uploads=0;
 bool failUpload=false;
 bool failLoad=false;
 Map<String,dynamic>? submitted;
 final pending=Completer<void>();
 KycSnapshot data=fixture.snapshot();
 @override Future<KycSnapshot> load() async {
  if(failLoad) throw StateError('Load unavailable');
  return data;
 }
 @override Future<KycEvidence> upload(String type,String filename,Uint8List bytes) async {
  uploads++;
  if(failUpload) throw StateError('Unconfirmed upload');
  return fixture.evidence[type]!;
 }
 @override Future<void> submit(String id,Map<String,dynamic> body){submits++;submitted=body;return pending.future;}
}
Future<KycState> next(KycBloc bloc,KycEvent event,bool Function(KycState) predicate) {
 final future=bloc.stream.firstWhere(predicate);
 bloc.add(event);
 return future;
}
Future<void> prepare(KycBloc bloc) async{
 await next(bloc,const KycLoad(),(s)=>s.snapshot!=null&&!s.busy);
 await next(bloc,KycUpload('photo_id','id.pdf',Uint8List(1)),(s)=>s.evidence.containsKey('photo_id')&&!s.busy);
 await next(bloc,KycUpload('proof_of_address','address.pdf',Uint8List(1)),(s)=>s.evidence.length==2&&!s.busy);
 await next(bloc,const KycConsentChanged('terms',true),(s)=>s.accepted.length==1);
 await next(bloc,const KycConsentChanged('privacy',true),(s)=>s.accepted.length==2);
}
void main(){
 test('stale read cannot reopen acknowledged draft; newer returned revision can',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  await next(bloc,const KycSubmit(),(s)=>s.busy);
  final confirmed=bloc.stream.firstWhere((s)=>s.confirmed);
  repo.pending.complete();
  await confirmed;
  await next(bloc,const KycLoad(),(s)=>!s.busy&&s.requiresReload);
  expect(bloc.state.confirmed,isTrue);
  bloc.add(KycUpload('photo_id','duplicate.pdf',Uint8List(1)));
  await Future<void>.delayed(Duration.zero);
  expect(repo.uploads,2);
  final original=fixture.snapshot();
  repo.data=KycSnapshot(const [KycApplication(id:'app',applicationType:'identity_kyc',
    status:'returned',currentRevision:1,version:3)],original.countries,original.legal,original.profile);
  await next(bloc,const KycLoad(),(s)=>!s.busy&&!s.requiresReload);
  expect(bloc.state.confirmed,isFalse);
  expect(bloc.state.snapshot?.application?.canSubmit,isTrue);
  expect(bloc.state.accepted,isEmpty);
  expect(repo.submits,1);
  await bloc.close();
 });
 test('refresh rejects wrong-type or duplicate recovered identities',() async{
  final repo=FakeKycRepository();
  final original=fixture.snapshot();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  repo.data=KycSnapshot(original.applications,original.countries,original.legal,original.profile,
    recovered:const [KycEvidence('proof_of_address','photo','wrong.pdf'),
      KycEvidence('proof_of_address','address','address.pdf'),
      KycEvidence('proof_of_address','address','duplicate.pdf')]);
  await next(bloc,const KycLoad(),(s)=>!s.busy);
  expect(bloc.state.evidence,isEmpty);
  expect(bloc.state.accepted,isEmpty);
  await bloc.close();
 });
 test('ambiguous upload fences retry until authoritative recovery',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  repo.failUpload=true;
  await next(bloc,KycUpload('photo_id','replacement.pdf',Uint8List(1)),(s)=>s.requiresReload&&!s.busy);
  expect(bloc.state.accepted,isEmpty);
  bloc.add(KycUpload('photo_id','retry.pdf',Uint8List(1)));
  await Future<void>.delayed(Duration.zero);
  expect(repo.uploads,3);
  final original=fixture.snapshot();
  repo.data=KycSnapshot(original.applications,original.countries,original.legal,original.profile,
    recovered:fixture.evidence.values.toList());
  await next(bloc,const KycLoad(),(s)=>!s.busy&&!s.requiresReload);
  expect(bloc.state.evidence.length,2);
  expect(bloc.state.accepted,isEmpty);
  await bloc.close();
 });
 test('failed refresh preserves confirmed submission acknowledgement',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  await next(bloc,const KycSubmit(),(s)=>s.busy);
  final confirmed=bloc.stream.firstWhere((s)=>s.confirmed);
  repo.pending.complete();
  await confirmed;
  repo.failLoad=true;
  await next(bloc,const KycLoad(),(s)=>!s.busy&&s.requiresReload);
  expect(bloc.state.confirmed,isTrue);
  expect(repo.submits,1);
  await bloc.close();
 });
 test('review freezes inputs and does not dispatch until explicit confirmation',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  final draft=fixture.draft();
  await next(bloc,KycReviewRequested(draft),(s)=>s.review!=null&&!s.busy);
  expect(repo.submits,0);
  draft.fields['firstName']='Changed after review';
  await next(bloc,const KycSubmit(),(s)=>s.busy);
  expect(repo.submitted?['firstName'],'Test');
  final confirmed=bloc.stream.firstWhere((s)=>s.confirmed);
  repo.pending.complete();
  await confirmed;
  expect(repo.submits,1);
  await bloc.close();
 });
 test('refresh or cancel invalidates review and unreviewed submission cannot dispatch',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  await next(bloc,const KycReviewCancelled(),(s)=>s.review==null&&!s.busy);
  await next(bloc,const KycSubmit(),(s)=>!s.busy);
  expect(repo.submits,0);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  await next(bloc,const KycLoad(),(s)=>!s.busy);
  expect(bloc.state.review,isNull);
  await next(bloc,const KycSubmit(),(s)=>!s.busy);
  expect(repo.submits,0);
  await bloc.close();
 });

 test('only server-listed evidence can be recovered and refresh discards withdrawn evidence',() async{
  final repo=FakeKycRepository();
  final original=fixture.snapshot();
  repo.data=KycSnapshot(original.applications,original.countries,original.legal,original.profile,
    recovered:fixture.evidence.values.toList());
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await next(bloc,const KycLoad(),(s)=>s.snapshot!=null&&!s.busy);
  await next(bloc,const KycRecover('foreign'),(s)=>!s.busy);
  expect(bloc.state.evidence,isEmpty);
  await next(bloc,const KycRecover('photo'),(s)=>s.evidence.length==1&&!s.busy);
  repo.data=original;
  await next(bloc,const KycLoad(),(s)=>!s.busy&&s.snapshot==original);
  expect(bloc.state.evidence,isEmpty);
  await bloc.close();
 });
 test('duplicate submit is suppressed and ambiguous result requires reload',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  final busy=next(bloc,const KycSubmit(),(s)=>s.busy);
  bloc.add(const KycSubmit());
  await busy;
  final failed=bloc.stream.firstWhere((s)=>s.requiresReload&&!s.busy);
  repo.pending.completeError(ApiException(409,'legal_version_changed'));
  final result=await failed;
  expect(repo.submits,1);
  expect(result.accepted,isEmpty);
  expect(result.requiresReload,true);
  await bloc.close();
 });
 test('late picker events cannot replace reviewed or confirmed evidence',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  bloc.add(KycUpload('photo_id','late.pdf',Uint8List(1)));
  bloc.add(const KycRecover('photo'));
  bloc.add(KycReviewRequested(fixture.draft()));
  await Future<void>.delayed(Duration.zero);
  expect(repo.uploads,2);
  expect(bloc.state.review,isNotNull);
  expect(bloc.state.evidence['photo_id']?.filename,'id.pdf');
  await next(bloc,const KycSubmit(),(s)=>s.busy);
  final confirmed=bloc.stream.firstWhere((s)=>s.confirmed);
  repo.pending.complete();
  await confirmed;
  bloc.add(KycUpload('photo_id','late.pdf',Uint8List(1)));
  bloc.add(KycReviewRequested(fixture.draft()));
  await Future<void>.delayed(Duration.zero);
  expect(repo.uploads,2);
  expect(repo.submits,1);
  expect(bloc.state.confirmed,isTrue);
  await bloc.close();
 });
 test('identity switch during submission discards completion',() async{
  final repo=FakeKycRepository();
  var current=true;
  final bloc=KycBloc(repo,isCurrent:()=>current);
  await prepare(bloc);
  await next(bloc,KycReviewRequested(fixture.draft()),(s)=>s.review!=null&&!s.busy);
  await next(bloc,const KycSubmit(),(s)=>s.busy);
  current=false;
  repo.pending.complete();
  await bloc.close();
  expect(bloc.state.confirmed,false);
 });
}
