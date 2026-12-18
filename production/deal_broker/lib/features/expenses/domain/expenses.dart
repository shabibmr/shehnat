typedef ExpenseJson = Map<String,dynamic>;

String expenseId(Object? value) {
  if(value is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value)) {
    throw const FormatException('Invalid identifier');
  }
  return value;
}
BigInt expenseCents(Object? value,{bool signed=false}) {
  if(value is! String || !(signed?RegExp(r'^-?(0|[1-9][0-9]{0,19})$'):RegExp(r'^(0|[1-9][0-9]{0,19})$')).hasMatch(value)) {
    throw const FormatException('Invalid minor units');
  }
  return BigInt.parse(value);
}
String expenseMoney(BigInt value) {
  final n=value.abs(),h=BigInt.from(100);
  return '${value.isNegative?'-':''}${n~/h}.${(n%h).toString().padLeft(2,'0')}';
}
String expenseText(String value,int max) {
  final text=value.trim();
  if(text.isEmpty||text.length>max)throw const FormatException('Invalid expense text');
  return text;
}

final class ExpenseRecord {
  ExpenseRecord.fromJson(ExpenseJson j):id=expenseId(j['id']),kind=j['expense_kind'] as String,
    description=j['description'] as String,status=j['status'] as String,version=j['version'] as int,
    createdAt=j['created_at'] as String?,
    planned=expenseCents(j['planned_amount_cents']),
    actual=j['actual_amount_cents']==null?null:expenseCents(j['actual_amount_cents']),
    paid=j['paid_cents']==null?null:expenseCents(j['paid_cents']),
    journalId=j['ledger_transaction_id']==null?null:expenseId(j['ledger_transaction_id']) {
    if(version<1||(paid==null)!=(journalId==null)||
       (paid!=null&&(actual==null||paid!=actual||status!='closed'))) {
      throw const FormatException('Inconsistent expense record');
    }
  }
  final String id,kind,description,status;
  final int version;
  final BigInt planned;
  final BigInt? actual,paid;
  final String? journalId,createdAt;
  bool sameRecord(ExpenseRecord other)=>id==other.id&&kind==other.kind&&description==other.description&&status==other.status&&version==other.version&&planned==other.planned&&actual==other.actual&&paid==other.paid&&journalId==other.journalId&&createdAt==other.createdAt;
  bool get paymentConfirmed=>status=='closed'&&paid!=null&&journalId!=null;
  /// The planned amount on each row is the bucket budget, not a line allocation.
  /// Never sum these repeated amounts across expense proposals.
  BigInt? get individualBudgetDifference=>actual==null?null:actual!-planned;
}
final class ExpenseSnapshot {
  ExpenseSnapshot.fromJson(ExpenseJson j):items=List.unmodifiable((j['items'] as List).map((e)=>
    ExpenseRecord.fromJson(Map<String,dynamic>.from(e as Map)))),
    hasMore=j['hasMore'] as bool,executionEnabled=j['executionEnabled'] as bool,
    totalPaid=expenseCents(j['paidCents']);
  ExpenseSnapshot._(List<ExpenseRecord> rows,this.hasMore,this.executionEnabled,this.totalPaid):items=List.unmodifiable(rows);
  final List<ExpenseRecord> items;
  final bool hasMore,executionEnabled;
  final BigInt totalPaid;
  bool sameTotals(ExpenseSnapshot other)=>totalPaid==other.totalPaid&&executionEnabled==other.executionEnabled;

  /// The server total covers the whole shipment, not the current cursor page.
  ExpenseSnapshot append(ExpenseSnapshot next){
    if(!hasMore||items.isEmpty||items.length%100!=0||!sameTotals(next)||next.items.isEmpty||next.items.length>100||(next.hasMore&&next.items.length!=100)){
      throw StateError('Expense history changed');
    }
    final rows=[...items,...next.items],ids=<String>{},journals=<String>{};
    var observed=BigInt.zero;
    for(final row in rows){
      if(!ids.add(row.id)||row.createdAt==null){throw StateError('Invalid expense history');}
      if(row.paid!=null){
        if(!journals.add(row.journalId!)){throw StateError('Duplicate expense payment');}
        observed+=row.paid!;
      }
    }
    if(observed>totalPaid||(!next.hasMore&&observed!=totalPaid)){throw StateError('Expense paid total inconsistent');}
    return ExpenseSnapshot._(rows,next.hasMore,executionEnabled,totalPaid);
  }
}
final class ExpenseCategory {
  ExpenseCategory({required this.id,required this.name}){expenseId(id);expenseText(name,100);}
  final String id,name;
}
final class ExpenseEvidence {
  ExpenseEvidence({required this.versionId,required this.documentType,required this.scanStatus}){
    expenseId(versionId);
    if(documentType!='expense_evidence'||scanStatus!='clean')throw StateError('Clean expense evidence required');
  }
  final String versionId,documentType,scanStatus;
}
final class ExpenseDraft {
  ExpenseDraft({required this.kind,required this.categoryId,required this.description,
    required this.amountCents,required this.evidence,this.stepId}){
    if(!const {'goods','step','unplanned'}.contains(kind)||(kind=='step')!=(stepId!=null)) {
      throw const FormatException('Invalid expense kind or step');
    }
    expenseId(categoryId);if(stepId!=null)expenseId(stepId);
    expenseText(description,1000);
    final amount=expenseCents(amountCents);
    if(amount<BigInt.one||amount>BigInt.from(1000000000))throw const FormatException('Expense outside permitted range');
  }
  final String kind,categoryId,description,amountCents;
  final String? stepId;
  final ExpenseEvidence evidence;
  ExpenseJson toJson()=>{'kind':kind,'categoryId':categoryId,'description':description.trim(),
    'amountCents':amountCents,'documentVersionId':evidence.versionId,if(stepId!=null)'stepId':stepId};
}
final class ExpenseIntent {
  ExpenseIntent({required this.actorId,required this.shipmentId,required this.key,required this.draft}){
    expenseId(actorId);expenseId(shipmentId);
    if(!RegExp(r'^[A-Za-z0-9_.:-]{1,100}$').hasMatch(key))throw const FormatException('Invalid command key');
  }
  final String actorId,shipmentId,key;
  final ExpenseDraft draft;
}
final class ExpenseReceipt {
  ExpenseReceipt.fromJson(ExpenseJson j):id=expenseId(j['id']),status=j['status'] as String,
    version=j['version'] as int,replayed=j['replayed'] as bool {
    if(version<1||!const {'proposed','approved','rejected','closed'}.contains(status))throw const FormatException('Invalid proposal response');
  }
  final String id,status;
  final int version;
  final bool replayed;
}

final class OverrunQuote {
  OverrunQuote.fromJson(ExpenseJson j):expenseIdValue=expenseId(j['expenseId']),
    listingId=expenseId(j['listingId']),expenseVersion=j['expenseVersion'] as int,
    amount=expenseCents(j['amountCents']),excess=expenseCents(j['budgetExcessCents']),
    proceeds=expenseCents(j['proceedsCents']),shortfall=expenseCents(j['shortfallCents']),
    availableCapital=expenseCents(j['availableCapitalCents'],signed:true){
    if(expenseVersion<1||excess>amount||proceeds>amount)throw const FormatException('Invalid quote');
  }
  final String expenseIdValue,listingId;
  final int expenseVersion;
  final BigInt amount,excess,proceeds,shortfall,availableCapital;
}
final class OverrunRecord {
  OverrunRecord.fromJson(ExpenseJson j):id=expenseId(j['id']),expense=expenseId(j['expense_id']),
    status=j['status'] as String,reason=j['reason'] as String,decisionReason=j['decision_reason'] as String?,
    version=j['version'] as int,shipmentId=expenseId(j['shipment_id']),evidenceId=expenseId(j['evidence_version_id']),
    createdAt=j['created_at'] as String,proceeds=expenseCents(j['proceeds_cents']),
    amount=expenseCents(j['amount_cents']),excess=expenseCents(j['budget_excess_cents']),
    shortfall=expenseCents(j['shortfall_cents']),contributionId=j['contribution_id']==null?null:expenseId(j['contribution_id']),
    journalId=j['journal_id']==null?null:expenseId(j['journal_id']){
    if(version<1){throw const FormatException('Invalid overrun revision');}
  }
  final int version;
  final String id,expense,status,reason,shipmentId,evidenceId,createdAt;
  final BigInt proceeds;
  bool sameRecord(OverrunRecord other)=>id==other.id&&expense==other.expense&&status==other.status&&reason==other.reason&&decisionReason==other.decisionReason&&version==other.version&&shipmentId==other.shipmentId&&evidenceId==other.evidenceId&&createdAt==other.createdAt&&amount==other.amount&&excess==other.excess&&shortfall==other.shortfall&&proceeds==other.proceeds&&contributionId==other.contributionId&&journalId==other.journalId;
  final String? decisionReason,contributionId,journalId;
  final BigInt amount,excess,shortfall;
  bool get contributionRecorded=>contributionId!=null&&journalId!=null;
}
final class OverrunSummary {
  OverrunSummary.fromJson(ExpenseJson j):listingId=expenseId(j['listingId']),
    originalTarget=expenseCents(j['originalTargetCents']),initialCapital=expenseCents(j['initialCapitalCents']),
    overrunCapital=expenseCents(j['overrunCapitalCents'],signed:true),totalCapital=expenseCents(j['totalNetCapitalCents'],signed:true),
    expectedEscrow=j['expectedEscrowCents']==null?null:expenseCents(j['expectedEscrowCents'],signed:true),actualEscrow=j['actualEscrowCents']==null?null:expenseCents(j['actualEscrowCents'],signed:true),
    reconciliation=j['reconciliationStatus'] as String,hasMore=j['hasMore'] as bool,
    items=List.unmodifiable((j['items'] as List).map((e)=>OverrunRecord.fromJson(Map<String,dynamic>.from(e as Map))));
  final String listingId,reconciliation;
  final BigInt originalTarget,initialCapital,overrunCapital,totalCapital;
  final BigInt? expectedEscrow,actualEscrow;
  final bool hasMore;
  final List<OverrunRecord> items;
  bool sameTotals(OverrunSummary other)=>listingId==other.listingId&&originalTarget==other.originalTarget&&initialCapital==other.initialCapital&&overrunCapital==other.overrunCapital&&totalCapital==other.totalCapital&&expectedEscrow==other.expectedEscrow&&actualEscrow==other.actualEscrow&&reconciliation==other.reconciliation;
}

final class ExpensePlan{
 ExpensePlan.fromDetail(String listingId,String shipmentId,ExpenseJson d):
   listingId=expenseId(listingId),shipmentId=expenseId(shipmentId),
   approvedVersionId=expenseId((d['listing'] as Map)['approved_version_id']),
   listingStatus=(d['listing'] as Map)['status'] as String{
   final l=d['listing'] as Map,p=d['plan'];
   if(l['id']!=listingId||p is! Map||p['id']!=approvedVersionId)throw StateError('Approved plan required');
   final sh=(d['shipments'] as List).whereType<Map>().singleWhere((s)=>s['id']==shipmentId);
   goods=expenseCents(sh['expected_goods_cost_cents']);
   final rawSteps=(sh['steps'] as List).cast<Map>();
   steps=Map.unmodifiable({for(final s in rawSteps)expenseId(s['id']):expenseCents(s['planned_cost_cents'])});
   names=Map.unmodifiable({for(final s in rawSteps)expenseId(s['id']):s['name'] as String});
   if(steps.length!=rawSteps.length){throw StateError('Duplicate approved steps');}
   amendmentOrigins=Map.unmodifiable({for(final s in rawSteps)expenseId(s['id']):s['amendment_origin_id']==null?null:expenseId(s['amendment_origin_id'])});
 }
 final String listingId,shipmentId,approvedVersionId,listingStatus;
 late final BigInt goods;
 late final Map<String,BigInt> steps;
 late final Map<String,String> names;
 late final Map<String,String?> amendmentOrigins;
 BigInt get originalTotal=>steps.entries.where((e)=>amendmentOrigins[e.key]==null).fold(goods,(sum,e)=>sum+e.value);
 BigInt get total=>steps.values.fold(goods,(a,b)=>a+b);
 bool sameBudget(ExpensePlan other)=>listingId==other.listingId&&shipmentId==other.shipmentId&&approvedVersionId==other.approvedVersionId&&listingStatus==other.listingStatus&&goods==other.goods&&steps.length==other.steps.length&&steps.entries.every((e)=>other.steps[e.key]==e.value&&other.names[e.key]==names[e.key]&&other.amendmentOrigins[e.key]==amendmentOrigins[e.key]);
}
bool sameExpenseIntent(ExpenseIntent a,ExpenseIntent b)=>a.actorId==b.actorId&&a.shipmentId==b.shipmentId&&a.key==b.key&&
 a.draft.kind==b.draft.kind&&a.draft.categoryId==b.draft.categoryId&&a.draft.stepId==b.draft.stepId&&a.draft.description.trim()==b.draft.description.trim()&&
 a.draft.amountCents==b.draft.amountCents&&a.draft.evidence.versionId==b.draft.evidence.versionId;
ExpenseJson encodeExpenseIntent(ExpenseIntent i)=>{'actorId':i.actorId,'shipmentId':i.shipmentId,'key':i.key,'draft':i.draft.toJson()};
ExpenseIntent decodeExpenseIntent(ExpenseJson j){
 final d=j['draft'] as Map;
 return ExpenseIntent(actorId:j['actorId'] as String,shipmentId:j['shipmentId'] as String,key:j['key'] as String,
  draft:ExpenseDraft(kind:d['kind'] as String,categoryId:d['categoryId'] as String,description:d['description'] as String,amountCents:d['amountCents'] as String,stepId:d['stepId'] as String?,
   evidence:ExpenseEvidence(versionId:d['documentVersionId'] as String,documentType:'expense_evidence',scanStatus:'clean')));
}
final class SavedExpenseReceipt{
 const SavedExpenseReceipt(this.intent,this.receipt);
 final ExpenseIntent intent;final ExpenseReceipt receipt;
}
