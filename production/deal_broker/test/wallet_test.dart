import 'dart:convert';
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
import 'package:shehnat_deal_broker/features/funding/data/secure_deposit_store.dart';
import 'package:shehnat_deal_broker/features/wallet/data/wallet_repository.dart';
import 'package:shehnat_deal_broker/features/wallet/presentation/wallet_cubit.dart';

const id='11111111-1111-1111-1111-111111111111';

class Memory implements DepositRecordStorage{
  final values=<String,String>{};
  @override Future<String?> read(String key)async=>values[key];
  @override Future<void> write(String key,String value)async=>values[key]=value;
}

class Server{
  final posts=<(Map<String,dynamic>,String?)>[];
  /// Null accepts; otherwise the next request fails with this code and status.
  (int,String)? failure;
  bool drop=false,provisioned=true;
  BrokerApiClient client()=>BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((r)async{
    final path=r.url.path;
    if(r.method=='POST'){
      posts.add((Map<String,dynamic>.from(jsonDecode(r.body) as Map),r.headers['Idempotency-Key']));
      if(drop){drop=false;throw http.ClientException('lost');}
      final refused=failure;
      if(refused!=null)return http.Response(jsonEncode({'code':refused.$2}),refused.$1);
      return http.Response(jsonEncode({'id':id,'status':'pending','version':1,'replayed':posts.length>1}),201);
    }
    if(path=='/api/v1/me/wallet'&&!provisioned)return http.Response(jsonEncode({'code':'wallet_not_provisioned'}),409);
    return http.Response(jsonEncode(switch(path){
      '/api/v1/me'=>{'id':id,'accountType':'customer','partyId':id,'permissions':['listing.create']},
      '/api/v1/me/party'=>{'id':id,'status':'active','kyc_status':'approved'},
      '/api/v1/me/manager-profile'=>{'role':'active','profile':{'trading_name':'Synthetic'}},
      '/api/v1/me/listings'||'/api/v1/me/applications'=>{'items':[]},
      '/api/v1/me/wallet'=>{'currency':'USD','walletBalanceCents':'50000','withdrawalHoldCents':'0','complianceHoldCents':'0','withdrawalRestricted':false,'financialExecutionEnabled':false},
      '/api/v1/me/withdrawals/options/page'=>{'requestEnabled':true,'externalPayoutEnabled':false,'maxAmountCents':'1000000000','hasMoreBanks':false,'nextBankCursor':null,
        'banks':[{'id':id,'bank_name':'Synthetic Bank','account_last_four':'3456','version':2,'is_default':true}]},
      '/api/v1/me/withdrawals'=>{'hasMore':false,'externalPayoutEnabled':false,'items':[{'id':id,'amount_cents':'700','status':'paid','hold_status':'consumed','created_at':'2026-12-01T00:00:00Z'}]},
      '/api/v1/me/wallet/transactions'=>{'nextCursor':null,'items':[{'id':id,'kind':'wallet_topup_reversal','amount_cents':'-900','posted_at':'2026-12-02T00:00:00Z','account_kind':'wallet'}]},
      '/api/v1/me/wallet/top-ups'=>{'nextCursor':null,'items':[{'id':id,'amount_cents':'900','status':'reversed','created_at':'2026-12-02T00:00:00Z'}]},
      _=>throw StateError('Unexpected path $path'),
    }),200);
  }));
}

void main(){
  Future<(WalletCubit,Memory)> cubit(Server server,[Memory? memory])async{
    final api=server.client();
    addTearDown(api.invalidate);
    final storage=memory??Memory();
    var keys=0;
    final result=WalletCubit(WalletRepository(api,(path,body,{idempotencyKey})=>api.post(path,body,idempotencyKey:idempotencyKey),
      storage:storage,newKey:()=>'key-${++keys}'));
    addTearDown(result.close);
    await result.load();
    return (result,storage);
  }
  Future<void> ask(WalletCubit wallet){
    final snapshot=wallet.state.snapshot!;
    return wallet.request(snapshot.banks.items.single,snapshot.amountFrom('12.5')!);
  }

  test('sends the reviewed request once and forgets it when accepted',()async{
    final server=Server();
    final (wallet,storage)=await cubit(server);
    await ask(wallet);
    expect(server.posts.single.$1,{'bankAccountId':id,'bankVersion':2,'amountCents':'1250'});
    expect(server.posts.single.$2,'key-1');
    expect(wallet.state.notice,WalletNotice.requested);
    expect(wallet.state.pending,isNull);
    expect(storage.values.values.single,isEmpty);
  });

  test('only amounts within the balance can be requested',()async{
    final (wallet,_)=await cubit(Server());
    final snapshot=wallet.state.snapshot!;
    for(final bad in ['','0','-1','500.01','1.001','abc']){
      expect(snapshot.amountFrom(bad),isNull,reason:bad);
    }
    expect(snapshot.amountFrom('500'),BigInt.from(50000));
  });

  test('a lost reply keeps the request and retries it with the same key, even after restart',()async{
    final server=Server()..drop=true;
    final (wallet,storage)=await cubit(server);
    await ask(wallet);
    expect(wallet.state.notice,WalletNotice.unresolved);
    final (restarted,_)=await cubit(server,storage);
    expect(restarted.state.pending!.key,'key-1');
    await ask(restarted); // A second request is not started while one is unresolved.
    expect(server.posts,hasLength(1));
    await restarted.retry();
    expect(server.posts.last.$1,server.posts.first.$1);
    expect(server.posts.last.$2,server.posts.first.$2);
    expect(restarted.state.pending,isNull);
  });

  test('a first refusal discards the request; a refused retry keeps it',()async{
    final server=Server()..failure=(409,'withdrawal_rejected');
    final (wallet,_)=await cubit(server);
    await ask(wallet);
    expect(wallet.state.notice,WalletNotice.refused);
    expect(wallet.state.pending,isNull);
    server..failure=null..drop=true;
    await ask(wallet);
    server.failure=(409,'withdrawal_rejected');
    await wallet.retry();
    expect(wallet.state.pending,isNotNull);
    expect(wallet.state.notice,WalletNotice.unresolved);
  });

  test('a wallet with no money yet still shows history',()async{
    final (wallet,_)=await cubit(Server()..provisioned=false);
    expect(wallet.state.snapshot!.balance,isNull);
    expect(wallet.state.snapshot!.canRequest,isFalse);
    expect(wallet.state.snapshot!.withdrawals.items,hasLength(1));
  });

  testWidgets('approved broker sees balance and history on the wallet tab',(tester)async{
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize=const Size(400,2000);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api=Server().client();
    addTearDown(api.invalidate);
    final access=BrokerAccessRepository(api);
    await tester.pumpWidget(DealBrokerApp(repository:access,profileRepository:access));
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.text('My listings'))).go('/wallet');
    await tester.pumpAndSettle();
    expect(find.text('Available: USD 500.00'),findsOneWidget);
    expect(find.text('Paid · 2026-12-01'),findsOneWidget);
    expect(find.text('Reversed · 2026-12-02'),findsOneWidget);
    expect(find.text('Top-up reversed'),findsOneWidget);
    expect(find.widgetWithText(TextButton,'Request withdrawal'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
