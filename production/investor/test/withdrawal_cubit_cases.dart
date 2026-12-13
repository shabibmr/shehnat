import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/features/withdrawal/presentation/withdrawal_cubit.dart';

const bankId = '00000000-0000-4000-8000-000000000013';

class MemoryWithdrawalStore implements WithdrawalStore {
  final entries = <String, WithdrawalIntent>{};
  @override
  Future<WithdrawalIntent?> read(String account) async => entries[account];
  @override
  Future<void> write(String account, WithdrawalIntent intent) async {
    entries[account] = intent;
  }
  @override
  Future<void> clear(String account) async {
    entries.remove(account);
  }
}

class WithdrawalHarness {
  final store = MemoryWithdrawalStore();
  final commands = <WithdrawalIntent>[];
  final arrived = Completer<void>();
  Completer<void>? response;
  Completer<void>? nextOptionsResponse;
  Completer<void>? optionsArrived;
  bool loseFirstResponse = false;
  bool refuseReplay = false;
  bool failHistory = false;
  bool hasMoreBanks = false;
  final laterBankId='00000000-0000-4000-8000-000000000014';
  bool enabled = true;
  String maxAmountCents = '1000000000';
  bool current = true;
  bool allowed = true;
  int writes = 0;
  final readOffsets = <int>[];

  WithdrawalCubit cubit(String account, {bool Function()? session}) {
    final active = session ?? () => current;
    final client = ApiClient(
      baseUrl: 'https://withdrawal.test.invalid',
      token: account,
      httpClient: MockClient((request) async {
        final path = request.url.path;
        Object body;
        if (request.method == 'POST' && path.endsWith('/reviewed')) {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          final intent = WithdrawalIntent(
            payload['bankAccountId'] as String,
            payload['bankVersion'] as int,
            payload['amountCents'] as String,
            request.headers['Idempotency-Key']!,
          );
          // A browser Web Locks JS callback may enter outside the test zone.
          // Enforce the same invariant without a zone-dependent test matcher.
          if (store.entries[account]?.matches(intent) != true) {
            throw StateError('Withdrawal dispatched without matching durable intent');
          }
          commands.add(intent);
          final replay = writes > 0;
          if (replay && refuseReplay) {
            return http.Response('{"code":"withdrawal_rejected","requestId":"req-replay123"}',409);
          }
          if (!replay) {
            writes++;
          }
          if (!arrived.isCompleted) {
            arrived.complete();
          }
          final pending = response;
          if (pending != null) {
            await pending.future;
          }
          if (loseFirstResponse && commands.length == 1) {
            throw TimeoutException('Response lost after commit');
          }
          body = {'id':'request-1','status':'pending','version':1,
            'replayed':replay,if (!replay) 'ownerApprovalRequired':false};
        } else if (path.endsWith('/options/page')) {
          final requestedEnabled=enabled;
          final requestedMaximum=maxAmountCents;
          final pendingOptions=nextOptionsResponse;
          nextOptionsResponse=null;
          if(pendingOptions!=null){
            optionsArrived?.complete();
            await pendingOptions.future;
          }
          final later=request.url.queryParameters['after']!=null;
          final more=hasMoreBanks&&!later;
          body = {'requestEnabled':requestedEnabled,'externalPayoutEnabled':false,
            'maxAmountCents':requestedMaximum,'hasMoreBanks':more,'nextBankCursor':more?bankId:null,'banks':[
              {'id':later?laterBankId:bankId,'bank_name':'Synthetic Bank','account_last_four':'4321','version':later?4:3,'is_default':false}
            ]};
        } else if (path.endsWith('/wallet')) {
          body = {'currency':'USD','walletBalanceCents':writes==0?'100000':'98999',
            'withdrawalHoldCents':writes==0?'0':'1001','complianceHoldCents':'0',
            'withdrawalRestricted':false,'financialExecutionEnabled':false};
        } else if (path.endsWith('/withdrawals')) {
          final offset = int.parse(request.url.queryParameters['offset'] ?? '0');
          readOffsets.add(offset);
          if (failHistory) {
            return http.Response('{"code":"unavailable"}',503);
          }
          Map<String,dynamic> row(String id) => {'id':id,'amount_cents':'1001',
            'status':'pending','hold_status':'held','bank_name_snapshot':'Synthetic Bank',
            'bank_last_four_snapshot':'4321','created_at':'2026-01-01T00:00:00Z'};
          body = {'items':offset==0?[if(writes>0)row('request-1'),row('old-1')]:[row('old-1'),row('old-2')],
            'hasMore':offset==0,'externalPayoutEnabled':false};
        } else {
          throw StateError('Unexpected route: $path');
        }
        return http.Response(jsonEncode(body),200,headers:{'content-type':'application/json'});
      }),
    )..bindSessionGuard(active);
    final cubit = WithdrawalCubit(InvestorApi(client),account,store,
      current:active,canDispatch:()=>allowed);
    addTearDown(() async {
      await cubit.close();
      client.close();
    });
    return cubit;
  }
}

void registerWithdrawalCases() {
  test('later bank page is selectable with exact version and durable intent', () async {
    final f=WithdrawalHarness()..hasMoreBanks=true;
    final c=f.cubit('account-later-bank');
    await c.load();
    await c.loadMoreBanks();
    expect(c.state.data!.options.banks.map((b)=>b.id),[bankId,f.laterBankId]);
    expect(c.state.data!.options.hasMoreBanks,isFalse);
    await c.confirm(bank:c.state.data!.options.banks.last,input:'10.01');
    expect(f.commands.single.bankId,f.laterBankId);
    expect(f.commands.single.bankVersion,4);
  });

  test('a late options read cannot replace a newer refresh', () async {
    final f=WithdrawalHarness()..nextOptionsResponse=Completer<void>()..optionsArrived=Completer<void>();
    final blocked=f.nextOptionsResponse!;
    final c=f.cubit('account-read-generation');
    final first=c.load();
    await f.optionsArrived!.future;
    f.enabled=false;
    f.maxAmountCents='20000';
    await c.load();
    expect(c.state.data!.canRequest,isFalse);
    expect(c.state.data!.options.maxAmountCents,'20000');
    blocked.complete();
    await first;
    expect(c.state.data!.canRequest,isFalse);
    expect(c.state.data!.options.maxAmountCents,'20000');
    expect(c.state.busy,isFalse);
    expect(f.commands,isEmpty);
  });

  test('manual refresh and paging cannot replace in-flight withdrawal command state', () async {
    final f=WithdrawalHarness()..response=Completer<void>();
    final c=f.cubit('account-command-exclusion');
    await c.load();
    final pending=c.confirm(bank:c.state.data!.options.banks.single,input:'10.01');
    await f.arrived.future;
    final offsets=List<int>.of(f.readOffsets);
    await c.load();
    await c.loadMore();
    expect(c.state.busy,isTrue);
    expect(f.readOffsets,offsets);
    f.response!.complete();
    await pending;
    expect(c.state.receipt?.id,'request-1');
    expect(f.commands.length,1);
  });

  test('reviewed withdrawal persists exact cents and bank version, refreshes history and pages', () async {
    final f = WithdrawalHarness();
    final c = f.cubit('account-submit');
    await c.load();
    expect(f.commands,isEmpty);
    await c.confirm(bank:c.state.data!.options.banks.single,input:'10.01');
    expect(f.commands.single.amountCents,'1001');
    expect(f.commands.single.bankVersion,3);
    expect(f.commands.single.bankId,bankId);
    expect(f.writes,1);
    expect(f.store.entries,isEmpty);
    expect(c.state.receipt?.id,'request-1');
    expect(c.state.data!.wallet.walletBalanceCents,'98999');
    expect(c.state.data!.history.items.first.id,'request-1');
    await c.loadMore();
    expect(f.readOffsets,[0,0,2]);
    expect(c.state.data!.history.items.map((x)=>x.id),['request-1','old-1','old-2']);
    expect(c.state.receipt?.id,'request-1');
  });

  test('lost response recovers exact saved payload in a recreated client despite closed new-request gate', () async {
    final f = WithdrawalHarness()..loseFirstResponse=true;
    final first = f.cubit('account-replay');
    await first.load();
    await first.confirm(bank:first.state.data!.options.banks.single,input:'10.01');
    final saved = f.store.entries['account-replay']!;
    expect(first.state.intent?.matches(saved),isTrue);
    expect(first.state.receipt,isNull);
    f.enabled=false;
    final second = f.cubit('account-replay');
    await second.load();
    expect(second.state.intent?.matches(saved),isTrue);
    await second.confirm();
    expect(f.commands.length,2);
    expect(f.commands.every((x)=>x.matches(saved)),isTrue);
    expect(f.writes,1);
    expect(second.state.receipt?.replayed,isTrue);
    expect(f.store.entries,isEmpty);
  });

  test('definitively refused replay shows reconciliation guidance without clearing or replacing the saved request', () async {
    final f = WithdrawalHarness()..loseFirstResponse=true;
    final c = f.cubit('account-refused-replay');
    await c.load();
    await c.confirm(bank:c.state.data!.options.banks.single,input:'10.01');
    final saved=f.store.entries['account-refused-replay']!;
    f.refuseReplay=true;
    await c.confirm();
    expect(c.state.error,contains('Contact support'));
    expect(c.state.error,contains('req-replay123'));
    expect(c.state.intent?.matches(saved),isTrue);
    expect(c.state.receipt,isNull);
    expect(f.store.entries['account-refused-replay']?.matches(saved),isTrue);
    await c.confirm();
    expect(f.commands.every((x)=>x.matches(saved)),isTrue);
    expect(f.writes,1);
    f.refuseReplay=false;
    await c.confirm();
    expect(c.state.receipt?.replayed,isTrue);
    expect(f.store.entries,isEmpty);
    expect(f.writes,1);
  });

  test('revoked session fences a delayed receipt, isolates another account and preserves recovery', () async {
    final f = WithdrawalHarness()..response=Completer<void>();
    final old = f.cubit('account-retired');
    await old.load();
    final pending = old.confirm(bank:old.state.data!.options.banks.single,input:'10.01');
    await f.arrived.future;
    final saved = f.store.entries['account-retired']!;
    f.current=false;
    final other = f.cubit('account-other',session:()=>true);
    await other.load();
    expect(other.state.intent,isNull);
    f.response!.complete();
    await pending;
    expect(old.state.receipt,isNull);
    expect(other.state.receipt,isNull);
    expect(f.store.entries['account-retired']?.matches(saved),isTrue);
    expect(f.store.entries.containsKey('account-other'),isFalse);
    final restored = f.cubit('account-retired',session:()=>true);
    await restored.load();
    await restored.confirm();
    expect(restored.state.receipt?.replayed,isTrue);
    expect(f.writes,1);
    expect(f.commands.every((x)=>x.matches(saved)),isTrue);
  });

  test('confirmed receipt survives a history refresh failure and blocks a second command', () async {
    final f = WithdrawalHarness()..response=Completer<void>();
    final c = f.cubit('account-refresh');
    await c.load();
    final pending = c.confirm(bank:c.state.data!.options.banks.single,input:'10.01');
    await f.arrived.future;
    f.failHistory=true;
    f.response!.complete();
    await pending;
    expect(c.state.receipt?.id,'request-1');
    expect(c.state.error,contains('history could not be refreshed'));
    expect(c.state.intent,isNull);
    await c.confirm();
    expect(f.commands.length,1);
    f.failHistory=false;
    await c.load();
    expect(c.state.receipt?.id,'request-1');
    expect(c.state.data!.history.items.first.id,'request-1');
  });

  test('closed gate and revoked command access prevent new requests', () async {
    final f = WithdrawalHarness()..enabled=false;
    final c = f.cubit('account-blocked');
    await c.load();
    await c.confirm(bank:c.state.data!.options.banks.single,input:'10.01');
    expect(f.commands,isEmpty);
    f.enabled=true;
    await c.load();
    f.allowed=false;
    await c.confirm(bank:c.state.data!.options.banks.single,input:'10.01');
    expect(f.commands,isEmpty);
    expect(f.store.entries,isEmpty);
  });
}
