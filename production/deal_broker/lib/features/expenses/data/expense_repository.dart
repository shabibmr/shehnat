import 'dart:convert';
import '../../../core/data/api_client.dart';
import '../domain/expenses.dart';
import '../../settlement/domain/completion.dart' show verifiedEffectiveBudget, verifiedPaidExpenses;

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
  /// Read the same effective-plan projections used by completion diagnostics.
  /// No settlement authority or new financial write capability is implied.
  Future<BigInt?> effectiveBudget(ExpensePlan reviewed)async{
    if(!const {'live','completed'}.contains(reviewed.listingStatus)){return null;}
    final party=await _managerParty();
    final before=await plan(reviewed.listingId,reviewed.shipmentId);
    if(!reviewed.sameBudget(before)){throw StateError('Approved budget changed');}
    final executionPath='/api/v1/shipments/${reviewed.shipmentId}/execution';
    final amendmentPath='/api/v1/shipments/${reviewed.shipmentId}/amendments?offset=0';
    final execution=await api.get(executionPath),amendment=await api.get(amendmentPath);
    final budget=verifiedEffectiveBudget({
      'id':reviewed.shipmentId,
      'expected_goods_cost_cents':reviewed.goods.toString(),
      'steps':[for(final id in reviewed.steps.keys){'id':id,'amendment_origin_id':reviewed.amendmentOrigins[id]}],
    },execution,amendment);
    if(jsonEncode(await api.get(executionPath))!=jsonEncode(execution)||
       jsonEncode(await api.get(amendmentPath))!=jsonEncode(amendment)||
       !reviewed.sameBudget(await plan(reviewed.listingId,reviewed.shipmentId))){
      throw StateError('Effective budget changed');
    }
    await _recheck(party);
    return budget;
  }
  Future<ExpenseSnapshot> load(String shipmentId)async{
    final party=await _managerParty();
    final raw=await api.get('/api/v1/shipments/${expenseId(shipmentId)}/expenses');
    verifiedPaidExpenses(raw);
    final result=ExpenseSnapshot.fromJson(raw);
    await _recheck(party);
    return result;
  }
  /// Migration 170's cursor is the last expense ID in the same shipment.
  /// Re-read the entire displayed prefix on both sides of the next page;
  /// this detects observed drift, not an atomic database snapshot.
  Future<ExpenseSnapshot> moreExpenses(String shipmentId,ExpenseSnapshot base)async{
    final party=await _managerParty();
    if(!base.hasMore||base.items.isEmpty||base.items.length%100!=0){throw StateError('Invalid expense history prefix');}
    final path='/api/v1/shipments/${expenseId(shipmentId)}/expenses';
    Future<ExpenseSnapshot> read(String? after)async{
      final page=ExpenseSnapshot.fromJson(await api.get('$path?limit=100${after==null?'':'&after=${Uri.encodeQueryComponent(after)}'}'));
      if(!base.sameTotals(page)||page.items.length>100||(page.hasMore&&page.items.length!=100)){throw StateError('Expense history changed');}
      await _recheck(party);
      return page;
    }
    Future<void> verifyPrefix()async{
      String? cursor;
      for(var offset=0;offset<base.items.length;offset+=100){
        final page=await read(cursor);
        if(!page.hasMore||page.items.length!=100){throw StateError('Expense history changed');}
        for(var i=0;i<100;i++){
          if(!base.items[offset+i].sameRecord(page.items[i])){throw StateError('Expense history changed');}
        }
        cursor=page.items.last.id;
      }
    }
    await verifyPrefix();
    final result=base.append(await read(base.items.last.id));
    await verifyPrefix();
    await _recheck(party);
    return result;
  }
  Future<OverrunSummary> overruns(String listingId,{int offset=0})async{
    final party=await _managerParty();
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    final r=OverrunSummary.fromJson(await api.get('/api/v1/listings/${expenseId(listingId)}/overrun-requests?offset=$offset'));
    if(r.listingId!=listingId||r.items.length>100||(r.hasMore&&r.items.length!=100)||r.items.map((row)=>row.id).toSet().length!=r.items.length){throw StateError('Invalid overrun page');}
    await _recheck(party);
    return r;
  }
  /// Offset pages are not an atomic snapshot. Verify the already displayed prefix
  /// before and after obtaining a new page; fail closed on observed drift.
  Future<OverrunSummary> moreOverruns(String listingId,OverrunSummary base,List<OverrunRecord> prefix)async{
    if(base.listingId!=listingId||prefix.isEmpty||prefix.length>100000||prefix.length%100!=0){throw StateError('Invalid history prefix');}
    final known=prefix.map((r)=>r.id).toSet();
    if(known.length!=prefix.length){throw StateError('Duplicate history');}
    Future<void> verifyPrefix()async{
      for(var offset=0;offset<prefix.length;offset+=100){
        final page=await overruns(listingId,offset:offset);
        if(!base.sameTotals(page)||!page.hasMore||page.items.length!=100){throw StateError('Overrun history changed');}
        for(var i=0;i<100;i++){
          if(!prefix[offset+i].sameRecord(page.items[i])){throw StateError('Overrun history changed');}
        }
      }
    }
    await verifyPrefix();
    final next=await overruns(listingId,offset:prefix.length);
    if(!base.sameTotals(next)||next.items.length>100||next.items.isEmpty||(next.hasMore&&next.items.length!=100)||next.items.any((row)=>!known.add(row.id))){throw StateError('Overrun history changed');}
    await verifyPrefix();
    return next;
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
