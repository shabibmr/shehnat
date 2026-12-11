import 'dart:convert';
import '../../../core/data/api_client.dart';
import '../domain/expenses.dart';

typedef ExpensePost=Future<ExpenseJson> Function(String path,ExpenseJson body,{String? idempotencyKey});
abstract interface class ExpenseIntentStore {
  Future<ExpenseIntent?> pending(String actorId,String shipmentId);
  /// Atomically persist a new command or return the existing one.
  Future<ExpenseIntent> reserve(ExpenseIntent intent);
  Future<void> confirm(ExpenseIntent intent,ExpenseReceipt receipt);
}

final class ExpenseRepository {
  const ExpenseRepository(this.api,this.post,{required this.actorId,required this.store,required this.newKey});
  final BrokerApiClient api;
  final ExpensePost post;
  final String actorId;
  final ExpenseIntentStore store;
  final String Function() newKey;

  Future<ExpenseSnapshot> load(String shipmentId)async=>ExpenseSnapshot.fromJson(
    await api.get('/api/v1/shipments/${expenseId(shipmentId)}/expenses'));
  Future<OverrunSummary> overruns(String listingId,{int offset=0})async{
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    final r=OverrunSummary.fromJson(await api.get('/api/v1/listings/${expenseId(listingId)}/overrun-requests?offset=$offset'));
    if(r.listingId!=listingId)throw StateError('Unexpected listing');
    return r;
  }
  Future<OverrunQuote> quote(String listingId,ExpenseRecord expense)async{
    if(expense.status!='proposed')throw StateError('Quote unavailable');
    final q=OverrunQuote.fromJson(await api.get('/api/v1/expenses/${expense.id}/overrun-quote'));
    if(q.listingId!=listingId||q.expenseIdValue!=expense.id||q.expenseVersion!=expense.version)throw StateError('Expense changed');
    return q;
  }
  Future<ExpenseIntent?> pending(String shipmentId)=>store.pending(expenseId(actorId),expenseId(shipmentId));
  Future<ExpenseReceipt> submit(String shipmentId,ExpenseDraft draft)async{
    if(await pending(shipmentId)!=null)throw StateError('Reconcile existing expense first');
    final proposed=ExpenseIntent(actorId:actorId,shipmentId:shipmentId,key:newKey(),draft:draft);
    final saved=await store.reserve(proposed);
    if(saved.actorId!=actorId||saved.shipmentId!=shipmentId||saved.key!=proposed.key||
        jsonEncode(saved.draft.toJson())!=jsonEncode(draft.toJson()))throw StateError('Existing expense requires reconciliation');
    return _send(saved);
  }
  Future<ExpenseReceipt> retry(String shipmentId)async{
    final saved=await pending(shipmentId);
    if(saved==null||saved.actorId!=actorId||saved.shipmentId!=shipmentId)throw StateError('No matching command');
    return _send(saved);
  }
  Future<ExpenseReceipt> _send(ExpenseIntent intent)async{
    final r=ExpenseReceipt.fromJson(await post('/api/v1/shipments/${intent.shipmentId}/expenses',
      intent.draft.toJson(),idempotencyKey:intent.key));
    await store.confirm(intent,r);
    return r;
  }
}
