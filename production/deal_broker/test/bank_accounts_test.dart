import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_deal_broker/app.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_access_repository.dart';
import 'package:shehnat_deal_broker/features/bank_accounts/data/bank_account_repository.dart';
import 'package:shehnat_deal_broker/features/bank_accounts/presentation/bank_accounts_cubit.dart';

const id='11111111-1111-1111-1111-111111111111';
final account={'id':id,'bankName':'Synthetic Bank','lastFour':'3456','status':'verified','decisionReason':null,'version':2};
final request=NewBankAccount(countryId:'country-1',bankName:'Synthetic Bank',holderName:'Synthetic',iban:'',
  accountNumber:'00012345',swiftCode:'ABCDAEAA',proofName:'proof.png',proofBytes:Uint8List.fromList([1,2,3]));

class Server{
  final posts=<(String,Map<String,dynamic>)>[];
  String? addError;
  bool removed=false;
  BrokerApiClient client()=>BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((r)async{
    final path=r.url.path;
    if(r.method=='POST'){
      posts.add((path,Map<String,dynamic>.from(jsonDecode(r.body) as Map)));
      if(path=='/api/v1/me/bank-accounts'&&addError!=null)return http.Response(jsonEncode({'code':addError}),409);
      if(path.endsWith('/remove'))removed=true;
      return http.Response(jsonEncode({'documentVersionId':'proof-1'}),200);
    }
    return http.Response(jsonEncode(switch(path){
      '/api/v1/me'=>{'id':id,'accountType':'customer','partyId':id,'permissions':['listing.create']},
      '/api/v1/me/party'=>{'id':id,'status':'active','kyc_status':'approved'},
      '/api/v1/me/manager-profile'=>{'role':'active','profile':{'trading_name':'Synthetic'}},
      '/api/v1/me/listings'||'/api/v1/me/applications'=>{'items':[]},
      '/api/v1/me/bank-accounts'=>{'items':removed?[]:[account],'nextCursor':null},
      '/api/v1/meta/countries'=>{'items':[{'id':'country-1','name':'India'}]},
      _=>throw StateError('Unexpected path $path'),
    }),200);
  }));
}

void main(){
  Future<BankAccountsCubit> cubit(Server server)async{
    final api=server.client();
    addTearDown(api.invalidate);
    final result=BankAccountsCubit(BankAccountRepository(api,(path,body)=>api.post(path,body)));
    addTearDown(result.close);
    await result.load();
    return result;
  }

  test('uploads the proof first, then sends the account that uses it',()async{
    final server=Server();
    final banks=await cubit(server);
    expect(await banks.add(request),isTrue);
    expect(server.posts.first.$1,'/api/v1/me/documents');
    expect(server.posts.first.$2['documentType'],'bank_proof');
    expect(server.posts.first.$2['mimeType'],'image/png');
    expect(server.posts.last.$1,'/api/v1/me/bank-accounts');
    expect(server.posts.last.$2,{
      'bankCountryId':'country-1','bankName':'Synthetic Bank','accountHolderName':'Synthetic',
      'accountNumber':'00012345','swiftCode':'ABCDAEAA','proofDocumentVersionId':'proof-1',
    });
    expect(banks.state.notice,BankNotice.submitted);
  });

  test('a refused account keeps the list and carries the server reason',()async{
    final banks=await cubit(Server()..addError='bank_account_exists');
    expect(await banks.add(request),isFalse);
    expect(banks.state.notice,BankNotice.addFailed);
    expect(banks.state.code,'bank_account_exists');
    expect(banks.state.snapshot!.accounts,hasLength(1));
  });

  testWidgets('approved broker opens bank accounts from the wallet and removes one',(tester)async{
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize=const Size(400,1600);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server=Server();
    final api=server.client();
    addTearDown(api.invalidate);
    final access=BrokerAccessRepository(api);
    await tester.pumpWidget(DealBrokerApp(repository:access,profileRepository:access));
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.text('My listings'))).go('/wallet');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton,'Bank accounts'));
    await tester.pumpAndSettle();
    expect(find.text('•••• 3456 · Verified'),findsOneWidget);
    await tester.tap(find.byTooltip('Remove Synthetic Bank'));
    await tester.pumpAndSettle();
    expect(server.posts,isEmpty);
    await tester.tap(find.widgetWithText(TextButton,'Remove'));
    await tester.pumpAndSettle();
    expect(server.posts.single.$1,'/api/v1/me/bank-accounts/$id/remove');
    expect(server.posts.single.$2,{'version':2});
    expect(find.text('Account removed.'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
