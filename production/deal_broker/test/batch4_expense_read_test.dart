import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/expenses/data/expense_repository.dart';
import 'package:shehnat_deal_broker/features/expenses/data/secure_expense_store.dart';
import 'package:shehnat_deal_broker/features/expenses/domain/expenses.dart';
import 'package:shehnat_deal_broker/features/expenses/presentation/bloc/expense_bloc.dart';

const actor='11111111-1111-1111-1111-111111111111';
const party='22222222-2222-2222-2222-222222222222';
const listing='33333333-3333-3333-3333-333333333333';
const shipment='44444444-4444-4444-4444-444444444444';
const revision='55555555-5555-5555-5555-555555555555';
const addedStep='66666666-6666-6666-6666-666666666666';
class ForbiddenStorage implements ExpenseRecordStorage {
  int accesses=0;
  @override Future<String?> read(String key)async{accesses++;throw StateError('Storage must remain unused');}
  @override Future<void> write(String key,String value)async{accesses++;throw StateError('Storage must remain unused');}
}
class Fixture {
  bool approved=true, revokeAfterRead=false, wrongOwner=false, inconsistentPaid=false;
  int expenseReads=0,historyReads=0;
  bool pagedExpenses=false,expensePrefixChanged=false,duplicateExpense=false,wrongExpenseTotal=false,duplicateJournal=false,revokedOnNext=false;
  final expenseCursors=<String?>[];
  String expenseRowId(int n)=>'00000000-0000-0000-0000-${n.toString().padLeft(12,'0')}';
  bool paged=false,changePrefix=false,duplicateNext=false,amended=false,mismatchedRevision=false;
  ExpenseJson history(int offset){
    historyReads++;
    final items=paged?List.generate(offset==0?100:1,(i){
      final n=offset==0?i:(duplicateNext?0:100);
      final rowId='00000000-0000-0000-0000-${n.toString().padLeft(12,'0')}';
      return {'id':rowId,'expense_id':actor,'shipment_id':shipment,'evidence_version_id':revision,'version':changePrefix&&historyReads>1&&offset==0&&i==0?2:1,'status':'proposed','reason':'Synthetic','decision_reason':null,'created_at':'2026-12-13T00:00:00Z','amount_cents':'100','budget_excess_cents':'50','shortfall_cents':'25','proceeds_cents':'25','contribution_id':null,'journal_id':null};
    }):<ExpenseJson>[];
    return {'listingId':listing,'originalTargetCents':'100','initialCapitalCents':'100','overrunCapitalCents':'-10','totalNetCapitalCents':'90','expectedEscrowCents':'90','actualEscrowCents':'90','reconciliationStatus':'matched','hasMore':paged&&offset==0,'items':items};
  }
  final storage=ForbiddenStorage();
  late final ExpenseRepository repo=ExpenseRepository(
    BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((request)async{
      expect(request.method,'GET');
      final path=request.url.path;
      final Object body=switch(path){
        '/api/v1/me'=>{'id':actor,'accountType':'customer','partyId':party},
        '/api/v1/me/party'=>{'id':party,'status':'active','kyc_status':'approved'},
        '/api/v1/me/manager-profile'=>{'role':approved?'active':'suspended','profile':{}},
        '/api/v1/me/listings/$listing'=>{'listing':{'id':listing,'manager_party_id':wrongOwner?actor:party,'approved_version_id':revision,'status':'live'},'plan':{'id':revision},'shipments':[{'id':shipment,'expected_goods_cost_cents':'100','steps':amended?[{'id':addedStep,'name':'Added','planned_cost_cents':'30','amendment_origin_id':revision}]:[]}]},
        '/api/v1/shipments/$shipment/execution'=>{'shipmentId':shipment,'planRevision':amended?1:0,'steps':amended?[{'id':addedStep,'shipment_id':shipment,'amendment_origin_id':revision,'effective_cost_cents':25,'status':'pending'}]:[]},
        '/api/v1/shipments/$shipment/amendments'=>{'shipmentId':shipment,'planRevision':mismatchedRevision?2:(amended?1:0),'effectivePlan':{'steps':amended?[{'id':addedStep,'costCents':'25'}]:[]}},
        '/api/v1/shipments/$shipment/expenses'=>expenseData(request.url.queryParameters['after']),
        '/api/v1/listings/$listing/overrun-requests'=>history(int.parse(request.url.queryParameters['offset']!)),
        _=>throw StateError('Unexpected read: $path'),
      };
      return http.Response(jsonEncode(body),200,headers:{'content-type':'application/json'});
    })),(_,_,{idempotencyKey})async=>throw StateError('Mutation must remain disabled'),actorId:actor,
    store:SecureExpenseIntentStore(storage),newKey:()=>throw StateError('No key allowed'));
  ExpenseJson expenseData(String? after){
    expenseReads++;
    expenseCursors.add(after);
    if(revokeAfterRead||(revokedOnNext&&after!=null)){approved=false;}
    if(pagedExpenses){
      if(after!=null)expect(after,expenseRowId(1));
      final rows=List.generate(after==null?100:1,(i){
        final n=after==null?100-i:(duplicateExpense?1:0);
        final paid=n==100||after!=null;
        return {'id':expenseRowId(n),'expense_kind':'goods','description':'Expense $n','status':paid?'closed':'proposed','version':expensePrefixChanged&&after==null&&i==0?2:1,'planned_amount_cents':'100','actual_amount_cents':'10','paid_cents':paid?'10':null,'ledger_transaction_id':paid?expenseRowId(n==100||duplicateJournal?201:202):null,'created_at':'2026-12-13T00:00:00Z'};
      });
      return {'items':rows,'hasMore':after==null,'executionEnabled':false,'paidCents':wrongExpenseTotal?'21':'20'};
    }
    return {'items':[],'hasMore':false,'executionEnabled':false,'paidCents':inconsistentPaid?'1':'0'};
  }
}
void main(){
  test('expense read rejects unsupported paid total before rendering',()async{
    final f=Fixture()..inconsistentPaid=true;
    await expectLater(f.repo.load(shipment),throwsStateError);
  });
  test('restricted manager cannot read expenses',()async{
    final f=Fixture()..approved=false;
    await expectLater(f.repo.load(shipment),throwsStateError);
    expect(f.expenseReads,0);
  });
  test('manager revocation during read discards response',()async{
    final f=Fixture()..revokeAfterRead=true;
    await expectLater(f.repo.load(shipment),throwsStateError);
    expect(f.expenseReads,1);
  });
  test('different listing owner fails approved plan read',()async{
    final f=Fixture()..wrongOwner=true;
    await expectLater(f.repo.plan(listing,shipment),throwsStateError);
  });
  test('read-only BLoC never opens command storage or enables writes',()async{
    final f=Fixture();
    final bloc=ExpenseBloc(f.repo,listing,shipment);
    addTearDown(bloc.close);
    final state=await bloc.load();
    expect(state.plan!.total,BigInt.from(100));
    expect(state.effectiveBudget,BigInt.from(100));
    expect(state.overruns!.overrunCapital,BigInt.from(-10));
    expect(state.storageReady,isFalse);
    expect(state.canWrite,isFalse);
    expect(f.storage.accesses,0);
  });
  test('shipment expenses distinguish effective amended budget from recorded and original costs',()async{
    final f=Fixture()..amended=true;
    final bloc=ExpenseBloc(f.repo,listing,shipment);
    addTearDown(bloc.close);
    final state=await bloc.load();
    expect(state.plan!.originalTotal,BigInt.from(100));
    expect(state.plan!.total,BigInt.from(130));
    expect(state.effectiveBudget,BigInt.from(125));
    expect(state.canWrite,isFalse);
    expect(f.storage.accesses,0);
  });
  test('expense effective budget rejects mismatched plan revision',()async{
    final f=Fixture()..amended=true..mismatchedRevision=true;
    final plan=await f.repo.plan(listing,shipment);
    await expectLater(f.repo.effectiveBudget(plan),throwsStateError);
  });
  test('expense cursor history uses server-wide total and rechecks prefix',()async{
    final f=Fixture()..pagedExpenses=true;
    final base=await f.repo.load(shipment);
    final all=await f.repo.moreExpenses(shipment,base);
    expect(all.items.length,101);
    expect(all.hasMore,isFalse);
    expect(all.totalPaid,BigInt.from(20));
    expect(f.expenseCursors,[null,null,f.expenseRowId(1),null]);
    expect(f.storage.accesses,0);
  });
  test('expense cursor rejects changed earlier record',()async{
    final f=Fixture()..pagedExpenses=true;
    final base=await f.repo.load(shipment);
    f.expensePrefixChanged=true;
    await expectLater(f.repo.moreExpenses(shipment,base),throwsStateError);
  });
  test('expense cursor rejects duplicate expense and duplicate journal across pages',()async{
    final f=Fixture()..pagedExpenses=true;
    final base=await f.repo.load(shipment);
    f.duplicateExpense=true;
    await expectLater(f.repo.moreExpenses(shipment,base),throwsStateError);
    f.duplicateExpense=false;f.duplicateJournal=true;
    await expectLater(f.repo.moreExpenses(shipment,base),throwsStateError);
  });
  test('terminal expense cursor must reconcile all paid cents',()async{
    final f=Fixture()..pagedExpenses=true..wrongExpenseTotal=true;
    final base=await f.repo.load(shipment);
    await expectLater(f.repo.moreExpenses(shipment,base),throwsStateError);
  });
  test('revoked manager cannot append next expense page',()async{
    final f=Fixture()..pagedExpenses=true..revokedOnNext=true;
    final base=await f.repo.load(shipment);
    await expectLater(f.repo.moreExpenses(shipment,base),throwsStateError);
  });
  test('stable overrun history appends only new rows',()async{
    final f=Fixture()..paged=true;
    final base=await f.repo.overruns(listing);
    final next=await f.repo.moreOverruns(listing,base,base.items);
    expect(next.items.length,1);
    expect(next.hasMore,isFalse);
    expect(f.historyReads,4);
  });
  test('overrun prefix revision change is rejected',()async{
    final f=Fixture()..paged=true;
    final base=await f.repo.overruns(listing);
    f.changePrefix=true;
    await expectLater(f.repo.moreOverruns(listing,base,base.items),throwsStateError);
  });
  test('overrun duplicate across pages is rejected',()async{
    final f=Fixture()..paged=true;
    final base=await f.repo.overruns(listing);
    f.duplicateNext=true;
    await expectLater(f.repo.moreOverruns(listing,base,base.items),throwsStateError);
  });
}
