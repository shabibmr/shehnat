import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_state.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'participation_fixtures.dart';

void main(){
 test('live discovery combines exact category and country filters with case insensitive search',()async{
  final data=await DiscoveryRepository(InvestorApi(InvestorFixture().client())).load();
  expect(DiscoveryState(data:data,query:'AGRICULTURAL',category:'food',origin:'IN',destination:'AE').visible.length,1);
  expect(DiscoveryState(data:data,query:'India').visible.length,1);
  expect(DiscoveryState(data:data,category:'other').visible,isEmpty);
  expect(DiscoveryState(data:data,destination:'IN').visible,isEmpty);
 });
 test('empty server list is not replaced by synthetic opportunities',()async{
  final data=await DiscoveryRepository(InvestorApi(InvestorFixture(empty:true).client())).load();
  expect(data.listings,isEmpty);
 });
 test('discovery BLoC applies filters and keeps them across refresh',()async{
  final bloc=DiscoveryBloc(DiscoveryRepository(InvestorApi(InvestorFixture().client())),isCurrent:()=>true);
  addTearDown(bloc.close);
  final loaded=bloc.stream.firstWhere((s)=>s.data!=null);
  bloc.add(const DiscoveryRefreshRequested());await loaded;
  final filtered=bloc.stream.firstWhere((s)=>s.query=='missing');
  bloc.add(const DiscoveryFiltersChanged(query:'missing',category:'food',origin:null,destination:null));
  expect((await filtered).visible,isEmpty);
  final refreshed=bloc.stream.firstWhere((s)=>s.data!=null);
  bloc.add(const DiscoveryRefreshRequested());expect((await refreshed).visible,isEmpty);
 });
}
