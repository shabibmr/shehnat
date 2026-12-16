import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/profile/data/profile_repository.dart';
import 'package:shehnat_investor/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:shehnat_investor/features/profile/presentation/bloc/profile_event.dart';

class Fixture {
  int version=1;
  String name='Amina';
  bool conflict=false, permitted=true;
  String account='a';
  final patches=<Map<String,dynamic>>[];
  Completer<void>? wait;
  ProfileRepository repository()=>ProfileRepository(InvestorApi(ApiClient(baseUrl:'https://test.invalid',token:'fixture',httpClient:MockClient((r) async{
    Object body;
    if(r.method=='PATCH'){
      patches.add(Map<String,dynamic>.from(jsonDecode(r.body) as Map));
      if(conflict)return http.Response(jsonEncode({'code':'stale_version'}),409);
      name=patches.last['displayName'] as String;version++;
      body={'id':'p','display_name':name,'version':version};
    }else if(r.url.path=='/api/v1/me'){
      if(wait!=null)await wait!.future;
      body={'id':account,'accountType':'customer','partyId':'p','permissions':ifPermitted()};
    }else if(r.url.path=='/api/v1/me/party'){
      body={'id':'p','display_name':name,'first_name':'Amina','status':'active','kyc_status':'approved','version':version};
    }else if(r.url.path=='/api/v1/meta/countries'){
      body={'items':[{'id':'in','name':'India'},{'id':'ae','name':'United Arab Emirates'}]};
    }else{
      body={'version':version,'firstName':'Amina','dateOfBirth':'1990-01-01','nationalityId':'in','residenceId':'ae'};
    }
    return http.Response(jsonEncode(body),200);
  }))),'a');
  List<String> ifPermitted()=>permitted?['profile.own']:[];
}
Future<void> flush() async {await Future<void>.delayed(Duration.zero);}
void main(){
  test('repository sends only trimmed display name and exact optimistic version',() async{
    final f=Fixture(),repo=f.repository();
    final initial=await repo.load();
    await repo.saveDisplayName(initial,'  New name  ');
    expect(f.patches,[{'displayName':'New name','version':1}]);
    final saved=await repo.load();
    expect(saved.party.displayName,'New name');
    expect(saved.party.firstName,'Amina');
    expect(saved.identity['dateOfBirth'],'1990-01-01');
    expect(saved.countryName(saved.identity['nationalityId']),'India');
    expect(saved.countryName(saved.identity['residenceId']),'United Arab Emirates');
    expect(saved.countryName('unknown'),'Country name unavailable');
  });
  test('invalid name and revoked permission never submit',() async{
    final f=Fixture(),repo=f.repository();
    final initial=await repo.load();
    await expectLater(repo.saveDisplayName(initial,' '),throwsArgumentError);
    await expectLater(repo.saveDisplayName(initial,'x'*201),throwsArgumentError);
    f.permitted=false;
    await expectLater(repo.load(),throwsStateError);
    expect(f.patches,isEmpty);
  });
  test('stale version clears writable snapshot and requires explicit refresh',() async{
    final f=Fixture(),bloc=ProfileBloc(f.repository(),isCurrent:()=>true);
    addTearDown(bloc.close);
    final loaded=bloc.stream.firstWhere((s)=>s.canEdit);
    bloc.add(const ProfileRefreshRequested());await loaded;
    f.conflict=true;
    final failed=bloc.stream.firstWhere((s)=>s.requiresReload);
    bloc.add(const ProfileDisplayNameSaved('new'));await failed;
    expect(bloc.state.canEdit,isFalse);
    bloc.add(const ProfileDisplayNameSaved('another'));await flush();
    expect(f.patches.length,1);
    f.conflict=false;
    final refreshed=bloc.stream.firstWhere((s)=>s.canEdit);
    bloc.add(const ProfileRefreshRequested());await refreshed;
    expect(bloc.state.snapshot!.party.displayName,'Amina');
  });
  test('old session response cannot publish profile',() async{
    final f=Fixture();f.wait=Completer<void>();
    var current=true;
    final bloc=ProfileBloc(f.repository(),isCurrent:()=>current);
    bloc.add(const ProfileRefreshRequested());await flush();
    current=false;f.wait!.complete();await flush();
    expect(bloc.state.snapshot,isNull);
    expect(bloc.state.canEdit,isFalse);
    await bloc.close();
  });
  test('mismatched server account fails closed',() async{
    final f=Fixture();f.account='other';
    await expectLater(f.repository().load(),throwsStateError);
  });
}
