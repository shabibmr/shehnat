import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';
import '../domain/sales.dart';

typedef SalesPost=Future<SalesJson> Function(String path,SalesJson body,{String? idempotencyKey});
typedef SalesPatch=Future<SalesJson> Function(String path,SalesJson body);
abstract interface class SalesIntentStore {
  Future<SalesIntent?> pending(String actorId,String scopeId);
  Future<SalesIntent> reserve(SalesIntent intent);
  Future<void> confirm(SalesIntent intent,String resultId);
}
final class SalesRepository {
  const SalesRepository(this.api,{required this.post,required this.patch,required this.actorId,
    required this.store,required this.newKey});
  final BrokerApiClient api;
  final SalesPost post;
  final SalesPatch patch;
  final String actorId;
  final SalesIntentStore store;
  final String Function() newKey;

  Future<SaleSnapshot> load(String shipment)async{
    final s=SaleSnapshot.fromJson(await api.get('/api/v1/shipments/${salesId(shipment)}/sales'));
    if(s.shipmentId!=shipment)throw StateError('Unexpected shipment');
    return s;
  }
  Future<SalesJson> receipts(String sale,{int offset=0})=>_page('/api/v1/sales/${salesId(sale)}/receipts',offset);
  Future<SalesJson> shortfalls(String sale,{int offset=0})=>_page('/api/v1/sales/${salesId(sale)}/shortfalls',offset);
  Future<SalesJson> _page(String path,int offset){
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    return api.get('$path?offset=$offset');
  }
  Future<ProceedsSummary> proceeds(String listing,{int offset=0})async{
    final s=ProceedsSummary.fromJson(await _page('/api/v1/listings/${salesId(listing)}/proceeds-utilizations',offset));
    if(s.listingId!=listing)throw StateError('Unexpected listing');
    return s;
  }
  Future<SalesEvidence> upload(String shipment,String type,String filename,Uint8List bytes)async{
    salesId(shipment);
    if(!const {'sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence'}.contains(type)||
      filename.trim().isEmpty||filename.length>200||filename.contains('/')||filename.contains('\\')||
      bytes.isEmpty||bytes.length>5*1024*1024)throw const FormatException('Invalid evidence');
    final lower=filename.toLowerCase();
    final mime=lower.endsWith('.pdf')?'application/pdf':lower.endsWith('.png')?'image/png':
      lower.endsWith('.jpg')||lower.endsWith('.jpeg')?'image/jpeg':null;
    if(mime==null)throw const FormatException('Unsupported evidence type');
    final r=await post('/api/v1/shipments/$shipment/sale-evidence',{'documentType':type,
      'filename':filename,'mimeType':mime,'base64':base64Encode(bytes)});
    return SalesEvidence(shipmentId:shipment,type:type,versionId:salesId(r['documentVersionId']),scanStatus:r['scanStatus'] as String);
  }
  Future<SaleSnapshot> submitInvoice(SaleSnapshot reviewed,InvoiceDraft draft)async{
    draft.evidence.require(reviewed.shipmentId,'sale_invoice');
    final fresh=await load(reviewed.shipmentId),old=reviewed.sale,current=fresh.sale;
    if(old?.id!=current?.id||old?.version!=current?.version||old?.status!=current?.status)throw StateError('Invoice changed');
    if(current!=null&&!current.canCorrect)throw StateError('Invoice cannot be edited');
    final r=await post(current==null?'/api/v1/shipments/${fresh.shipmentId}/sales':'/api/v1/sales/${current.id}/submit',
      {...draft.toJson(),if(current!=null)'version':current.version});
    final id=salesId(r['id']);
    final confirmed=await load(fresh.shipmentId);
    if(confirmed.sale?.id!=id)throw StateError('Submission not confirmed');
    return confirmed;
  }
  Future<SalesIntent?> pending(String scope)=>store.pending(salesId(actorId),salesId(scope));
  Future<String> submitReceipt(SaleSnapshot reviewed,ReceiptDraft draft)async{
    draft.evidence.require(reviewed.shipmentId,'sale_receipt');
    final fresh=await load(reviewed.shipmentId),sale=fresh.sale;
    if(sale==null||!sale.canSubmitReceipt||sale.id!=reviewed.sale?.id||sale.version!=reviewed.sale?.version)throw StateError('Sale changed');
    // Overpayments are submitted as observations; server flags reconciliation.
    return _reserve(SalesIntent(actorId:actorId,scopeId:fresh.shipmentId,kind:'receipt',
      targetId:sale.id,key:newKey(),body:draft.toJson()));
  }
  Future<ReceiptRecord> correctReceipt(String shipment,String saleId,ReceiptRecord record,SalesEvidence evidence)async{
    evidence.require(shipment,'sale_receipt');
    final snapshot=await load(shipment);
    if(snapshot.sale?.id!=saleId||!record.canCorrect)throw StateError('Receipt correction unavailable');
    final r=await patch('/api/v1/receipts/${record.id}',{'version':record.version,'documentVersionId':evidence.versionId});
    if(r['id']!=record.id||r['version']!=record.version+1||r['status']!='pending')throw StateError('Correction not confirmed');
    return ReceiptRecord.fromJson({'id':record.id,'status':'pending','version':r['version'],
      'amount_cents':record.amount.toString(),'posted_receipt_id':null,'evidence_version_id':evidence.versionId});
  }
  Future<String> proposeProceeds(String listing,String targetShipment,ProceedsDraft draft)async{
    draft.evidence.require(targetShipment,'proceeds_evidence');
    final fresh=await proceeds(listing);
    final matches=fresh.receipts.where((r)=>r['id']==draft.receiptId).toList();
    if(fresh.reconciliation!='matched'||matches.length!=1||
      salesCents(matches.single['available_cents'],signed:true)<salesCents(draft.amountCents))throw StateError('Proceeds availability changed');
    // Target expense ownership, scope, budget and authorization are server checked.
    return _reserve(SalesIntent(actorId:actorId,scopeId:listing,kind:'proceeds',
      targetId:draft.expenseId,key:newKey(),body:draft.toJson()));
  }
  Future<String> _reserve(SalesIntent proposed)async{
    if(await pending(proposed.scopeId)!=null)throw StateError('Reconcile existing command first');
    final saved=await store.reserve(proposed);
    if(saved.actorId!=actorId||saved.scopeId!=proposed.scopeId||saved.kind!=proposed.kind||
      saved.targetId!=proposed.targetId||saved.key!=proposed.key||jsonEncode(saved.body)!=jsonEncode(proposed.body))throw StateError('Existing command requires reconciliation');
    return _send(saved);
  }
  Future<String> retry(String scope)async{
    final saved=await pending(scope);
    if(saved==null||saved.actorId!=actorId||saved.scopeId!=scope)throw StateError('No matching intent');
    return _send(saved);
  }
  Future<String> _send(SalesIntent intent)async{
    final path=intent.kind=='receipt'?'/api/v1/sales/${intent.targetId}/receipts':'/api/v1/expenses/${intent.targetId}/proceeds-utilizations';
    final r=await post(path,intent.body,idempotencyKey:intent.key);
    final id=salesId(r['id']);
    if(r['version'] is! int||r['status'] is! String||r['replayed'] is! bool)throw StateError('Unconfirmed command');
    await store.confirm(intent,id);return id;
  }
}
