typedef SalesJson = Map<String,dynamic>;

String salesId(Object? v){
  if(v is! String||!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v))throw const FormatException('Invalid identifier');
  return v;
}
String salesText(String v,int max){
  final s=v.trim();
  if(s.isEmpty||s.length>max)throw const FormatException('Invalid text');
  return s;
}
BigInt salesCents(Object? v,{bool signed=false}){
  if(v is! String||!(signed?RegExp(r'^-?(0|[1-9][0-9]{0,19})$'):RegExp(r'^(0|[1-9][0-9]{0,19})$')).hasMatch(v))throw const FormatException('Invalid cents');
  return BigInt.parse(v);
}
String salesMoney(BigInt v){
  final n=v.abs(),h=BigInt.from(100);
  return '${v.isNegative?'-':''}${n~/h}.${(n%h).toString().padLeft(2,'0')}';
}
String salesAmount(String v){
  final n=salesCents(v);
  if(n<BigInt.one||n>BigInt.parse('100000000000'))throw const FormatException('Amount outside permitted range');
  return v;
}
String invoiceDay(String v){
  final d=DateTime.tryParse(v);
  if(!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)||d==null||
    d.toIso8601String().substring(0,10)!=v||v.compareTo(DateTime.now().toIso8601String().substring(0,10))>0){throw const FormatException('Invalid invoice date');}
  return v;
}
final class SalesEvidence {
  SalesEvidence({required this.shipmentId,required this.type,required this.versionId,required String scanStatus}){
    salesId(shipmentId);salesId(versionId);
    if(!const {'sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence'}.contains(type)||scanStatus!='clean')throw StateError('Clean scoped evidence required');
  }
  final String shipmentId,type,versionId;
  void require(String shipment,String purpose){
    if(shipmentId!=shipment||type!=purpose)throw StateError('Evidence scope mismatch');
  }
}
final class InvoiceDraft {
  InvoiceDraft({required this.reference,required this.date,required this.amountCents,required this.evidence}){
    salesText(reference,200);invoiceDay(date);salesAmount(amountCents);
    if(evidence.type!='sale_invoice')throw StateError('Invoice evidence required');
  }
  final String reference,date,amountCents;
  final SalesEvidence evidence;
  SalesJson toJson()=>{'invoiceReference':reference.trim(),'invoiceDate':date,'amountCents':amountCents,'documentVersionId':evidence.versionId};
}
final class SaleRecord {
  SaleRecord.fromJson(SalesJson j):id=salesId(j['id']),status=j['status'] as String,
    version=j['version'] as int,reference=j['invoiceReference'] as String?,
    reason=j['decisionReason'] as String?,date=j['invoiceDate'] as String?,evidenceVersionId=j['evidenceVersionId']==null?null:salesId(j['evidenceVersionId']),invoice=salesCents(j['invoiceAmountCents']),
    expected=salesCents(j['expectedSaleCents']),received=salesCents(j['receivedCents']),
    shortfall=salesCents(j['approvedShortfallCents']),outstanding=salesCents(j['outstandingCents']),
    collectionStatus=j['collectionStatus'] as String {
    final remaining=invoice-received-shortfall;
    if(version<1||outstanding!=(remaining.isNegative?BigInt.zero:remaining))throw const FormatException('Inconsistent sale totals');
  }
  final String id,status,collectionStatus;
  final String? reference,reason,date,evidenceVersionId;
  final int version;
  final BigInt invoice,expected,received,shortfall,outstanding;
  bool get canCorrect=>status=='returned'||status=='draft';
  bool get canSubmitReceipt=>status=='confirmed'&&shortfall==BigInt.zero&&outstanding>BigInt.zero;
}
final class SaleSnapshot {
  SaleSnapshot.fromJson(SalesJson j):shipmentId=salesId(j['shipmentId']),
    operationalStage=j['operationalStage'] as int?,executionEnabled=j['executionEnabled'] as bool,
    collectionClosed=(j['collection'] as Map?)?['collectionClosed'] as bool?,
    sale=j['sale']==null?null:SaleRecord.fromJson(Map<String,dynamic>.from(j['sale'] as Map));
  final String shipmentId;
  final int? operationalStage;
  final bool executionEnabled;
  final SaleRecord? sale;
  final bool? collectionClosed;
  bool sameRead(SaleSnapshot other){
    final a=sale,b=other.sale;
    return shipmentId==other.shipmentId&&operationalStage==other.operationalStage&&executionEnabled==other.executionEnabled&&collectionClosed==other.collectionClosed&&(a==null?b==null:b!=null&&a.id==b.id&&a.version==b.version&&a.status==b.status&&a.reference==b.reference&&a.reason==b.reason&&a.date==b.date&&a.evidenceVersionId==b.evidenceVersionId&&a.invoice==b.invoice&&a.expected==b.expected&&a.received==b.received&&a.shortfall==b.shortfall&&a.outstanding==b.outstanding&&a.collectionStatus==b.collectionStatus);
  }
}
final class ReceiptDraft {
  ReceiptDraft({required this.amountCents,required this.receivedAt,required this.accountRef,
    required this.externalRef,required this.payer,required this.evidence}){
    salesAmount(amountCents);salesText(accountRef,200);salesText(externalRef,200);salesText(payer,200);
    if(receivedAt.isAfter(DateTime.now())||evidence.type!='sale_receipt')throw const FormatException('Invalid receipt');
  }
  final String amountCents,accountRef,externalRef,payer;
  final DateTime receivedAt;
  final SalesEvidence evidence;
  SalesJson toJson()=>{'amountCents':amountCents,'receivedAt':receivedAt.toUtc().toIso8601String(),
    'receivingAccountRef':accountRef.trim(),'externalReference':externalRef.trim(),
    'payerName':payer.trim(),'documentVersionId':evidence.versionId};
}
final class ReceiptRecord {
  ReceiptRecord.fromJson(SalesJson j):id=salesId(j['id']),status=j['status'] as String,
    version=j['version'] as int,amount=salesCents(j['amount_cents']),
    postedId=j['posted_receipt_id']==null?null:salesId(j['posted_receipt_id']),
    reason=j['decision_reason'] as String?,evidenceVersionId=j['evidence_version_id'] as String? {
    if(version<1||(status=='confirmed')!=(postedId!=null))throw const FormatException('Inconsistent receipt state');
  }
  final String id,status;
  final String? postedId,reason,evidenceVersionId;
  final int version;
  final BigInt amount;
  bool get posted=>status=='confirmed'&&postedId!=null;
  bool get canCorrect=>status=='returned'&&evidenceVersionId!=null;
}
final class ProceedsSummary {
  ProceedsSummary.fromJson(SalesJson j):listingId=salesId(j['listingId']),
    received=salesCents(j['receivedCents']),reserved=salesCents(j['reservedCents']),
    consumed=salesCents(j['consumedCents']),available=salesCents(j['availableCents'],signed:true),
    reconciliation=j['reconciliationStatus'] as String,executionEnabled=j['executionEnabled'] as bool,
    expectedEscrow=j['expectedEscrowCents']==null?null:salesCents(j['expectedEscrowCents'],signed:true),actualEscrow=j['actualEscrowCents']==null?null:salesCents(j['actualEscrowCents'],signed:true),
    capitalCommitted=j['capitalCommittedCents']==null?null:salesCents(j['capitalCommittedCents']),receiptsHasMore=j['receiptsHasMore']==true,
    hasMore=j['hasMore'] as bool,items=List.unmodifiable((j['items'] as List).map((e)=>Map<String,dynamic>.unmodifiable(e as Map))),
    receipts=List.unmodifiable((j['receipts'] as List).map((e)=>Map<String,dynamic>.unmodifiable(e as Map))) {
    if(available!=received-reserved-consumed)throw const FormatException('Inconsistent proceeds totals');
    sourceReceiptPage();
  }
  final String listingId,reconciliation;
  final BigInt received,reserved,consumed,available;
  final bool executionEnabled,hasMore,receiptsHasMore;
  final BigInt? expectedEscrow,actualEscrow,capitalCommitted;
  final List<SalesJson> items,receipts;
  /// Source receipts have their own offset and continuation, independent of utilization rows.
  SalesJson sourceReceiptPage(){
    final page=<String,dynamic>{'items':receipts,'hasMore':receiptsHasMore};
    for(final r in validateSalesPage(page)){
      salesId(r['shipment_id']);
      final amount=salesCents(r['amount_cents']),reserved=salesCents(r['reserved_cents']),consumed=salesCents(r['consumed_cents']);
      if(salesCents(r['available_cents'],signed:true)!=amount-reserved-consumed){throw StateError('Source receipt totals changed');}
    }
    return page;
  }
  bool sameTotals(ProceedsSummary other)=>listingId==other.listingId&&received==other.received&&reserved==other.reserved&&consumed==other.consumed&&available==other.available&&reconciliation==other.reconciliation&&executionEnabled==other.executionEnabled&&expectedEscrow==other.expectedEscrow&&actualEscrow==other.actualEscrow&&capitalCommitted==other.capitalCommitted;
  bool sameSourcePage(ProceedsSummary other)=>receiptsHasMore==other.receiptsHasMore&&receipts.length==other.receipts.length&&List.generate(receipts.length,(i)=>sameSalesFields(receipts[i],other.receipts[i])).every((v)=>v);
}
final class ProceedsDraft {
  ProceedsDraft({required this.receiptId,required this.expenseId,required this.amountCents,
    required this.reason,required this.evidence}){
    salesId(receiptId);salesId(expenseId);salesAmount(amountCents);salesText(reason,1000);
    if(evidence.type!='proceeds_evidence')throw StateError('Proceeds evidence required');
  }
  final String receiptId,expenseId,amountCents,reason;
  final SalesEvidence evidence;
  SalesJson toJson()=>{'receiptId':receiptId,'amountCents':amountCents,'reason':reason.trim(),'documentVersionId':evidence.versionId};
}
final class SalesIntent {
  SalesIntent({required this.actorId,required this.scopeId,required this.kind,required this.targetId,
    required this.key,required SalesJson body}):body=Map.unmodifiable(body){
    salesId(actorId);salesId(scopeId);salesId(targetId);
    if(!const {'receipt','proceeds'}.contains(kind)||!RegExp(r'^[A-Za-z0-9_.:-]{1,100}$').hasMatch(key))throw const FormatException('Invalid intent');
  }
  final String actorId,scopeId,kind,targetId,key;
  final SalesJson body;
}

bool invoiceMatches(SaleRecord? sale,InvoiceDraft d)=>sale!=null&&sale.reference==d.reference.trim()&&sale.date==d.date&&sale.invoice==salesCents(d.amountCents)&&sale.evidenceVersionId==d.evidence.versionId;
bool sameSalesIntent(SalesIntent a,SalesIntent b)=>a.actorId==b.actorId&&a.scopeId==b.scopeId&&a.kind==b.kind&&a.targetId==b.targetId&&a.key==b.key&&a.body.length==b.body.length&&a.body.entries.every((e)=>b.body.containsKey(e.key)&&b.body[e.key]==e.value);
SalesJson encodeSalesIntent(SalesIntent i)=>{'actorId':i.actorId,'scopeId':i.scopeId,'kind':i.kind,'targetId':i.targetId,'key':i.key,'body':i.body};
SalesIntent decodeSalesIntent(SalesJson j)=>SalesIntent(actorId:j['actorId'] as String,scopeId:j['scopeId'] as String,kind:j['kind'] as String,targetId:j['targetId'] as String,key:j['key'] as String,body:Map<String,dynamic>.from(j['body'] as Map));
final class SalesSubmission{
 const SalesSubmission(this.intent,this.resultId);
 final SalesIntent intent;final String resultId;
}
final class SalesAccount{
 SalesAccount(this.reference,this.label){salesText(reference,200);salesText(label,200);}
 final String reference,label;
}

/// Compare the complete scalar fields exposed in the actor-filtered read.
bool sameSalesFields(SalesJson a,SalesJson b)=>a.length==b.length&&a.entries.every((e)=>b.containsKey(e.key)&&b[e.key]==e.value);
List<SalesJson> validateSalesPage(SalesJson page){
  final rows=(page['items'] as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  final more=page['hasMore'] as bool;
  if(rows.length>100||(more&&rows.length!=100)||rows.map((r)=>salesId(r['id'])).toSet().length!=rows.length){throw StateError('Invalid sales page');}
  return rows;
}
