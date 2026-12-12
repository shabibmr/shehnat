import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/features/withdrawal/presentation/withdrawal_cubit.dart';

class _Store implements WithdrawalStore {
  @override
  Future<WithdrawalIntent?> read(String account) async => null;
  @override
  Future<void> write(String account,WithdrawalIntent intent) async {}
  @override
  Future<void> clear(String account) async {}
}

class _Api extends InvestorApi {
  _Api(super.client);
  final first=Completer<Map<String,dynamic>>();
  final second=Completer<Map<String,dynamic>>();
  final firstStarted=Completer<void>();
  final secondStarted=Completer<void>();
  int calls=0;
  @override
  Future<Map<String,dynamic>> withdrawalOptions(){
    if(++calls==1){firstStarted.complete();return first.future;}
    secondStarted.complete();return second.future;
  }
  @override
  Future<Map<String,dynamic>> wallet() async => {
    'currency':'USD','walletBalanceCents':'10000','withdrawalHoldCents':'0',
    'complianceHoldCents':'0','withdrawalRestricted':false,'financialExecutionEnabled':false,
  };
  @override
  Future<Map<String,dynamic>> withdrawals({int offset=0}) async => {'items':[],'hasMore':false};
}

Map<String,dynamic> options(String max)=>{'requestEnabled':false,'maxAmountCents':max,'banks':[],'hasMoreBanks':false};

void main(){
  test('older withdrawal load cannot replace the latest data',() async {
    final client=ApiClient(baseUrl:'https://test.invalid');
    addTearDown(client.close);
    final api=_Api(client);
    final cubit=WithdrawalCubit(api,'account',_Store(),current:()=>true,canDispatch:()=>false);
    addTearDown(cubit.close);
    final old=cubit.load();
    await api.firstStarted.future;
    final latest=cubit.load();
    await api.secondStarted.future;
    api.second.complete(options('20000'));
    await latest;
    api.first.complete(options('10000'));
    await old;
    expect(cubit.state.data?.options.maxAmountCents,'20000');
    expect(cubit.state.busy,isFalse);
  });
}
