import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_outcome.dart';
import 'package:shehnat_investor/features/withdrawal/presentation/withdrawal_cubit.dart';

import 'withdrawal_cubit_cases.dart' show MemoryWithdrawalStore, bankId;

const _id='00000000-0000-4000-8000-000000000055';
const _recorded={'state':'recorded','executionAuthorized':false,
  'receipt':{'id':_id,'status':'pending','version':1}};
const _unresolved={'state':'unresolved','executionAuthorized':false,'receipt':null};

void main() {
  test('read-only outcome validates state, receipt and disabled execution',(){
    expect(readWithdrawalOutcome(_unresolved),isNull);
    expect(readWithdrawalOutcome(_recorded)?.id,_id);
    expect(()=>readWithdrawalOutcome({..._recorded,'executionAuthorized':true}),throwsFormatException);
    expect(()=>readWithdrawalOutcome({..._recorded,'receipt':null}),throwsFormatException);
    expect(()=>readWithdrawalOutcome({..._unresolved,'receipt':_recorded['receipt']}),throwsFormatException);
  });

  for(final recorded in [false,true]){
    test('saved request outcome lookup does not replay command (recorded=$recorded)',() async {
      const account='outcome-account';
      const intent=WithdrawalIntent(bankId,3,'1001','saved-key');
      final store=MemoryWithdrawalStore();
      await store.write(account,intent);
      var lookups=0;
      var writes=0;
      final client=ApiClient(baseUrl:'https://withdrawal.test.invalid',token:account,
        httpClient:MockClient((request) async {
          final path=request.url.path;
          Object body;
          if(path.endsWith('/outcome')){
            lookups++;
            if(request.method!='POST'||request.headers['Idempotency-Key']!='saved-key'||
                request.headers['Authorization']!='Bearer $account'){
              throw StateError('Wrong outcome transport');
            }
            final payload=jsonDecode(request.body) as Map<String,dynamic>;
            if(payload['bankAccountId']!=bankId||payload['bankVersion']!=3||payload['amountCents']!='1001'){
              throw StateError('Wrong saved outcome identity');
            }
            body=recorded?_recorded:_unresolved;
          } else if(path.endsWith('/options/page')){
            body={'requestEnabled':false,'maxAmountCents':'1000000000','hasMoreBanks':false,'banks':[]};
          } else if(path.endsWith('/wallet')){
            body={'currency':'USD','walletBalanceCents':'98999','withdrawalHoldCents':'1001',
              'complianceHoldCents':'0','withdrawalRestricted':false,'financialExecutionEnabled':false};
          } else if(path.endsWith('/withdrawals')&&request.method=='GET'){
            body={'items':[],'hasMore':false};
          } else {
            writes++;
            throw StateError('Unexpected mutation: $path');
          }
          return http.Response(jsonEncode(body),200);
        }));
      final cubit=WithdrawalCubit(InvestorApi(client),account,store,current:()=>true,canDispatch:()=>true);
      addTearDown(() async {await cubit.close();client.close();});
      await cubit.load();
      expect(cubit.state.intent?.matches(intent),isTrue);
      await cubit.recoverRecorded();
      expect(lookups,1);
      expect(writes,0);
      expect(cubit.state.busy,isFalse);
      if(recorded){
        expect(cubit.state.receipt?.id,_id);
        expect(await store.read(account),isNull);
        expect(cubit.state.intent,isNull);
      }else{
        expect(cubit.state.receipt,isNull);
        expect(cubit.state.intent?.matches(intent),isTrue);
        expect((await store.read(account))?.matches(intent),isTrue);
      }
    });
  }
}
