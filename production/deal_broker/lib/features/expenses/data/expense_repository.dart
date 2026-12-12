import 'dart:convert';
import '../../../core/data/api_client.dart';
import '../domain/expenses.dart';

typedef ExpensePost=Future<ExpenseJson> Function(String path,ExpenseJson body,{String? idempotencyKey});
abstract interface class ExpenseIntentStore {
  Future<ExpenseIntent?> pending(String actorId,String shipmentId);
  /// Atomically persist a new command or return the existing one.
  Future<ExpenseIntent> reserve(ExpenseIntent intent);
  Future<void> confirm(ExpenseIntent intent,ExpenseReceipt receipt);
  Future<List<SavedExpenseReceipt>> receipts(String actorId,String shipmentId);
}

final class ExpenseRepository {
  const ExpenseRepository(this.api,this.post,{required this.actorId,required this.store,required this.newKey,this.allowWrites=false});
  final BrokerApiClient api;
  final ExpensePost post;
  final String actorId;
  final ExpenseIntentStore store;
  final String Function() newKey;
  final bool allowWrites;
  void _requireWrites(){
    if(!allowWrites||!isCurrent){throw StateError('Financial commands unavailable');}
  }

  bool get isCurrent=>api.session.isCurrent;
  Future<void> requireActor()async{
    final a=await api.get('/api/v1/me');
    if(!isCurrent||a['id']!=expenseId(actorId)||a['accountType']!='customer')throw StateError('Actor changed');
  }
  Future<void> requireManager()async{await _managerParty();}
  Future<String> _managerParty()async{
    await requireActor();
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['id']!=actorId||a['accountType']!='customer'||a['partyId'] is! String||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||m['role']!='active'||m['profile'] is! Map)throw StateError('Manager required');
    return expenseId(a['partyId']);
  }
  Future<void> _recheck(String party)async{
    if(await _managerParty()!=party){throw StateError('Manager scope changed');}
  }
  Future<ExpensePlan> plan(String listingId,String shipmentId)async{
    final party=await _managerParty();
    final detail=await api.get('/api/v1/me/listings/${expenseId(listingId)}');
    if(detail['listing'] is! Map||detail['listing']['manager_party_id']!=party){throw StateError('Owned listing required');}
    final result=ExpensePlan.fromDetail(listingId,shipmentId,detail);
    await _recheck(party);
    return result;
  }
  Future<ExpenseSnapshot> load(String shipmentId)async{
    final party=await _managerParty();
    final result=ExpenseSnapshot.fromJson(await api.get('/api/v1/shipments/${expenseId(shipmentId)}/expenses'));
    await _recheck(party);
    return result;
  }
  Future<OverrunSummary> overruns(String listingId,{int offset=0})async{
    final party=await _managerParty();
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    final r=OverrunSummary.fromJson(await api.get('/api/v1/listings/${expenseId(listingId)}/overrun-requests?offset=$offset'));
    if(r.listingId!=listingId)throw StateError('Unexpected listing');
    await _recheck(party);
    return r;
  }
  Future<OverrunQuote> quote(String listingId,ExpenseRecord expense)async{
    final party=await _managerParty();
    if(expense.status!='proposed')throw StateError('Quote unavailable');
    final q=OverrunQuote.fromJson(await api.get('/api/v1/expenses/${expense.id}/overrun-quote'));
    if(q.listingId!=listingId||q.expenseIdValue!=expense.id||q.expenseVersion!=expense.version)throw StateError('Expense changed');
    await _recheck(party);
    return q;
  }
  Future<ExpenseIntent?> pending(String shipmentId)async{await requireActor();return store.pending(expenseId(actorId),expenseId(shipmentId));}
  Future<List<SavedExpenseReceipt>> receipts(String shipmentId)async{await requireActor();return store.receipts(expenseId(actorId),expenseId(shipmentId));}
  Future<ExpenseReceipt> submit(String shipmentId,ExpenseDraft draft,{required ExpensePlan reviewed})async{
    _requireWrites();
    await requireManager();
    final fresh=await plan(reviewed.listingId,shipmentId);
    if(fresh.approvedVersionId!=reviewed.approvedVersionId||fresh.listingStatus!='live'||(draft.stepId!=null&&!fresh.steps.containsKey(draft.stepId)))throw StateError('Approved plan changed');
    if(await pending(shipmentId)!=null)throw StateError('Reconcile existing expense first');
    final proposed=ExpenseIntent(actorId:actorId,shipmentId:shipmentId,key:newKey(),draft:draft);
    final saved=await store.reserve(proposed);
    if(saved.actorId!=actorId||saved.shipmentId!=shipmentId||saved.key!=proposed.key||
        jsonEncode(saved.draft.toJson())!=jsonEncode(draft.toJson())){throw StateError('Existing expense requires reconciliation');}
    return _send(saved);
  }
  Future<ExpenseReceipt> retry(ExpenseIntent reviewed)async{
    _requireWrites();
    await requireManager();
    final saved=await pending(reviewed.shipmentId);
    if(saved==null||saved.actorId!=actorId||!sameExpenseIntent(saved,reviewed))throw StateError('No matching command');
    return _send(saved);
  }
  Future<ExpenseReceipt> _send(ExpenseIntent intent)async{
    _requireWrites();
    await requireManager();
    final r=ExpenseReceipt.fromJson(await post('/api/v1/shipments/${intent.shipmentId}/expenses',
      intent.draft.toJson(),idempotencyKey:intent.key));
    await store.confirm(intent,r);
    return r;
  }
}
