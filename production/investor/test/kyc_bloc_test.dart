import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_repository.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_data.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_bloc.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_event.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_state.dart';
import 'kyc_data_test.dart' as fixture;

class FakeKycRepository extends KycRepository {
 FakeKycRepository():super(InvestorApi(ApiClient(baseUrl:'https://example.invalid')));
 int submits=0;
 final pending=Completer<void>();
 @override Future<KycSnapshot> load() async=>fixture.snapshot();
 @override Future<KycEvidence> upload(String type,String filename,Uint8List bytes) async=>fixture.evidence[type]!;
 @override Future<void> submit(String id,Map<String,dynamic> body){submits++;return pending.future;}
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
 test('duplicate submit is suppressed and ambiguous result requires reload',() async{
  final repo=FakeKycRepository();
  final bloc=KycBloc(repo,isCurrent:()=>true);
  await prepare(bloc);
  final busy=next(bloc,KycSubmit(fixture.draft()),(s)=>s.busy);
  bloc.add(KycSubmit(fixture.draft()));
  await busy;
  final failed=bloc.stream.firstWhere((s)=>s.requiresReload&&!s.busy);
  repo.pending.completeError(ApiException(409,'legal_version_changed'));
  final result=await failed;
  expect(repo.submits,1);
  expect(result.accepted,isEmpty);
  expect(result.requiresReload,true);
  await bloc.close();
 });
 test('identity switch during submission discards completion',() async{
  final repo=FakeKycRepository();
  var current=true;
  final bloc=KycBloc(repo,isCurrent:()=>current);
  await prepare(bloc);
  await next(bloc,KycSubmit(fixture.draft()),(s)=>s.busy);
  current=false;
  repo.pending.complete();
  await bloc.close();
  expect(bloc.state.confirmed,false);
 });
}
