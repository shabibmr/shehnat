import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/router/app_router.dart';

AccessReady ready({bool permitted=true,String kyc='approved',String status='active',String partyId='p'})=>AccessReady(
 Account.fromJson({'id':'a','accountType':'customer','partyId':partyId,'permissions':ifPermitted(permitted)}),
 Party.fromJson({'id':'p','display_name':'Test','status':status,'kyc_status':kyc,'version':1}));
List<String> ifPermitted(bool allowed)=>allowed?['investment.create','profile.own']:['profile.own'];
Future<void> flush() async {await Future<void>.delayed(Duration.zero);}
void main(){
 test('permission, active party and KYC approval are all necessary',(){
  expect(ready().canInvest,isTrue);
  expect(ready(permitted:false).canInvest,isFalse);
  expect(ready(kyc:'rejected').canInvest,isFalse);
  expect(ready(status:'suspended').canInvest,isFalse);
  expect(ready(partyId:'other').canInvest,isFalse);
  expect(const AccessLoading().canInvest,isFalse);
  expect(const AccessUnavailable().canInvest,isFalse);
 });
 test('latest refresh wins and stale success cannot restore revoked permission',() async{
  final first=Completer<AccessReady>(),second=Completer<AccessReady>();var n=0;
  final bloc=AccessBloc(()=>n++==0?first.future:second.future,isCurrent:()=>true);
  bloc.add(const AccessRefreshRequested());await flush();
  bloc.add(const AccessRefreshRequested());await flush();
  second.complete(ready(permitted:false));await flush();
  expect(bloc.state,isA<AccessReady>());expect(bloc.state.canInvest,isFalse);
  first.complete(ready());await flush();
  expect(bloc.state.canInvest,isFalse);await bloc.close();
 });
 test('identity switch discards an old successful result',() async{
  final result=Completer<AccessReady>();var current=true;
  final bloc=AccessBloc(()=>result.future,isCurrent:()=>current);
  bloc.add(const AccessRefreshRequested());await flush();
  current=false;result.complete(ready());await flush();
  expect(bloc.state.canInvest,isFalse);expect(bloc.state,isA<AccessLoading>());
  await bloc.close();
 });
 test('refresh removes authorization immediately and failure stays closed',() async{
  final next=Completer<AccessReady>();var n=0;
  final bloc=AccessBloc(()=>n++==0?Future.value(ready()):next.future,isCurrent:()=>true);
  bloc.add(const AccessRefreshRequested());await flush();
  expect(bloc.state.canInvest,isTrue);
  bloc.add(const AccessRefreshRequested());await flush();
  expect(bloc.state.canInvest,isFalse);next.completeError(StateError('offline'));await flush();
  expect(bloc.state,isA<AccessUnavailable>());expect(bloc.state.canInvest,isFalse);
  await bloc.close();
 });
 test('financial command deep links fail closed; status remains reachable',(){
  for(final state in [const AccessLoading(),const AccessUnavailable(),ready(kyc:'returned'),ready(kyc:'rejected'),ready(status:'suspended')]){
   expect(accessRedirect(state,'/wallet/add'),'/kyc/status');
   expect(accessRedirect(state,'/wallet/withdraw'),'/kyc/status');
   expect(accessRedirect(state,'/kyc/status'),isNull);
  }
  expect(accessRedirect(ready(),'/wallet/withdraw'),isNull);
 });
}
