import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';
import '../domain/sales.dart';
import '../../expenses/data/expense_evidence_contract.dart';

typedef SalesPost=Future<SalesJson> Function(String path,SalesJson body,{String? idempotencyKey});
typedef SalesPatch=Future<SalesJson> Function(String path,SalesJson body);
abstract interface class SalesIntentStore {
  Future<SalesIntent?> pending(String actorId,String scopeId);
  Future<SalesIntent> reserve(SalesIntent intent);
  Future<void> confirm(SalesIntent intent,String resultId);
  Future<List<SalesSubmission>> submissions(String actorId,String scopeId);
}
final class SalesRepository {
  const SalesRepository(this.api,{required this.post,required this.patch,required this.actorId,
    required this.store,required this.newKey,this.allowWrites=false});
  final BrokerApiClient api;
  final SalesPost post;
  final SalesPatch patch;
  final String actorId;
  final SalesIntentStore store;
  final String Function() newKey;
  final bool allowWrites;
  void _requireWrites(){
    if(!allowWrites||!isCurrent){throw StateError('Financial commands unavailable');}
  }

  bool get isCurrent=>api.session.isCurrent;
  Future<void> requireActor()async{
    final a=await api.get('/api/v1/me');
    if(!isCurrent||a['id']!=salesId(actorId)||a['accountType']!='customer')throw StateError('Actor changed');
  }
  Future<void> requireManager()async{await _managerParty();}
  Future<String> _managerParty()async{
    await requireActor();
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['id']!=actorId||a['accountType']!='customer'||a['partyId'] is! String||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||m['role']!='active'||m['profile'] is! Map)throw StateError('Manager required');
    return salesId(a['partyId']);
  }
  Future<void> _recheck(String party)async{
    if(await _managerParty()!=party){throw StateError('Manager scope changed');}
  }
  Future<void> requireScope(String listing,String shipment)async{await approvedScope(listing,shipment);}
  Future<String> approvedScope(String listing,String shipment)async{
    final party=await _managerParty();
    final d=await api.get('/api/v1/me/listings/${salesId(listing)}'),l=d['listing'] as Map,p=d['plan'];
    if(l['id']!=listing||l['manager_party_id']!=party||p is! Map||p['id']!=l['approved_version_id']||(d['shipments'] as List).whereType<Map>().where((s)=>s['id']==salesId(shipment)).length!=1){throw StateError('Shipment scope mismatch');}
    final revision=salesId(l['approved_version_id']);
    await _recheck(party);
    return revision;
  }
  Future<SaleSnapshot> load(String shipment)async{
    final party=await _managerParty();
    final s=SaleSnapshot.fromJson(await api.get('/api/v1/shipments/${salesId(shipment)}/sales'));
    if(s.shipmentId!=shipment)throw StateError('Unexpected shipment');
    await _recheck(party);
    return s;
  }
  Future<SalesJson> receipts(String sale,{int offset=0})=>_page('/api/v1/sales/${salesId(sale)}/receipts',offset);
  Future<SalesJson> shortfalls(String sale,{int offset=0})=>_page('/api/v1/sales/${salesId(sale)}/shortfalls',offset);
  Future<SalesJson> _page(String path,int offset)async{
    final party=await _managerParty();
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    final result=await api.get('$path?offset=$offset');
    validateSalesPage(result);
    await _recheck(party);
    return result;
  }
  Future<ProceedsSummary> proceeds(String listing,{int offset=0})async{
    final s=ProceedsSummary.fromJson(await _page('/api/v1/listings/${salesId(listing)}/proceeds-utilizations',offset));
    if(s.listingId!=listing)throw StateError('Unexpected listing');
    return s;
  }
  Future<SalesJson> moreSources(String listing,ProceedsSummary base,List<SalesJson> prefix)async{
    if(base.listingId!=listing){throw StateError('Listing changed');}
    return moreHistory((offset)async{
      final p=await proceeds(listing,offset:offset);
      if(!base.sameTotals(p)){throw StateError('Proceeds changed');}
      return p.sourceReceiptPage();
    },prefix);
  }
  /// Re-read the previously displayed prefix around an offset request.
  /// This detects observed drift, not a transactional snapshot.
  Future<SalesJson> moreHistory(Future<SalesJson> Function(int) read,List<SalesJson> prefix)async{
    if(prefix.isEmpty||prefix.length>100000||prefix.length%100!=0){throw StateError('Invalid history prefix');}
    final known=prefix.map((r)=>salesId(r['id'])).toSet();
    if(known.length!=prefix.length){throw StateError('Duplicate history');}
    Future<void> verify()async{
      for(var offset=0;offset<prefix.length;offset+=100){
        final page=await read(offset),rows=validateSalesPage(page);
        if(page['hasMore']!=true||rows.length!=100){throw StateError('History changed');}
        for(var i=0;i<100;i++){
          if(!sameSalesFields(prefix[offset+i],rows[i])){throw StateError('History changed');}
        }
      }
    }
    await verify();
    final next=await read(prefix.length),rows=validateSalesPage(next);
    if(rows.isEmpty||rows.any((r)=>!known.add(salesId(r['id'])))){throw StateError('History changed');}
    await verify();
    return next;
  }
  /// Verify only a currently visible invoice or actor-visible receipt version.
  /// The backend checks document scope, scan status, storage integrity and audit.
  /// Bytes are deliberately not persisted, cached, or exposed to a new session.
  Future<void> verifyEvidence(String listing,SaleSnapshot reviewed,{ReceiptRecord? receipt,int offset=0})async{
    final revision=await approvedScope(listing,reviewed.shipmentId);
    final sale=reviewed.sale;
    final version=receipt==null?sale?.evidenceVersionId:receipt.evidenceVersionId;
    if(sale==null||version==null)throw StateError('Evidence unavailable');
    Future<void> checkRecord()async{
      if(!reviewed.sameRead(await load(reviewed.shipmentId)))throw StateError('Sale changed');
      if(receipt!=null){
        final page=await receipts(sale.id,offset:offset);
        final matching=validateSalesPage(page).where((r)=>r['id']==receipt.id).toList();
        if(matching.length!=1||matching.single['version']!=receipt.version||
          matching.single['status']!=receipt.status||matching.single['evidence_version_id']!=version){
          throw StateError('Receipt changed');
        }
      }
      if(await approvedScope(listing,reviewed.shipmentId)!=revision)throw StateError('Listing changed');
    }
    await checkRecord();
    await api.readSaleEvidence(reviewed.shipmentId,version);
    await checkRecord();
    if(!isCurrent)throw StateError('Session changed');
  }
  Future<SalesEvidence> upload(String shipment,String type,String filename,Uint8List bytes)async{
    _requireWrites();
    await requireManager();salesId(shipment);
    if(!const {'sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence'}.contains(type)){throw const FormatException('Invalid evidence purpose');}
    final payload=expenseEvidencePayload(filename,bytes)..['documentType']=type;
    final r=await post('/api/v1/shipments/$shipment/sale-evidence',payload);
    return SalesEvidence(shipmentId:shipment,type:type,versionId:salesId(r['documentVersionId']),scanStatus:r['scanStatus'] as String);
  }
  Future<SaleSnapshot> submitInvoice(SaleSnapshot reviewed,InvoiceDraft draft)async{
    _requireWrites();
    await requireManager();
    draft.evidence.require(reviewed.shipmentId,'sale_invoice');
    final fresh=await load(reviewed.shipmentId),old=reviewed.sale,current=fresh.sale;
    if(old?.id!=current?.id||old?.version!=current?.version||old?.status!=current?.status)throw StateError('Invoice changed');
    if(current!=null&&!current.canCorrect)throw StateError('Invoice cannot be edited');
    final result=await post(current==null?'/api/v1/shipments/${fresh.shipmentId}/sales':'/api/v1/sales/${current.id}/submit',
      {...draft.toJson(),if(current!=null)'version':current.version});
    final id=salesId(result['id']),confirmed=await load(fresh.shipmentId);
    if(confirmed.sale?.id!=id||!invoiceMatches(confirmed.sale,draft))throw StateError('Submission not confirmed');
    return confirmed;
  }
  Future<SalesIntent?> pending(String scope)async{await requireActor();return store.pending(salesId(actorId),salesId(scope));}
  Future<List<SalesSubmission>> submissions(String scope)async{await requireActor();return store.submissions(salesId(actorId),salesId(scope));}
  Future<String> submitReceipt(SaleSnapshot reviewed,ReceiptDraft draft)async{
    _requireWrites();
    await requireManager();
    draft.evidence.require(reviewed.shipmentId,'sale_receipt');
    final fresh=await load(reviewed.shipmentId),sale=fresh.sale;
    if(sale==null||!sale.canSubmitReceipt||sale.id!=reviewed.sale?.id||sale.version!=reviewed.sale?.version)throw StateError('Sale changed');
    // Overpayments are submitted as observations; server flags reconciliation.
    return _reserve(SalesIntent(actorId:actorId,scopeId:fresh.shipmentId,kind:'receipt',
      targetId:sale.id,key:newKey(),body:draft.toJson()));
  }
  Future<ReceiptRecord> correctReceipt(String shipment,String saleId,ReceiptRecord record,SalesEvidence evidence)async{
    _requireWrites();
    await requireManager();
    evidence.require(shipment,'sale_receipt');
    final snapshot=await load(shipment);
    if(snapshot.sale?.id!=saleId||!record.canCorrect)throw StateError('Receipt correction unavailable');
    final page=await receipts(saleId);
    final rows=(page['items'] as List).whereType<Map>().where((x)=>x['id']==record.id).toList();
    if(rows.length!=1||rows.single['version']!=record.version||rows.single['status']!='returned')throw StateError('Receipt changed or outside current page');
    final r=await patch('/api/v1/receipts/${record.id}',{'version':record.version,'documentVersionId':evidence.versionId});
    if(r['id']!=record.id||r['version']!=record.version+1||r['status']!='pending')throw StateError('Correction not confirmed');
    return ReceiptRecord.fromJson({'id':record.id,'status':'pending','version':r['version'],
      'amount_cents':record.amount.toString(),'posted_receipt_id':null,'evidence_version_id':evidence.versionId});
  }
  Future<String> proposeProceeds(String listing,String targetShipment,ProceedsDraft draft)async{
    _requireWrites();
    await requireManager();await requireScope(listing,targetShipment);
    draft.evidence.require(targetShipment,'proceeds_evidence');
    final expenses=await api.get('/api/v1/shipments/$targetShipment/expenses');
    if(!(expenses['items'] as List).whereType<Map>().any((e)=>e['id']==draft.expenseId&&const {'proposed','approved'}.contains(e['status'])))throw StateError('Target expense unavailable');
    final fresh=await proceeds(listing);
    final matches=fresh.receipts.where((r)=>r['id']==draft.receiptId).toList();
    if(fresh.reconciliation!='matched'||matches.length!=1||
      salesCents(matches.single['available_cents'],signed:true)<salesCents(draft.amountCents)){throw StateError('Proceeds availability changed');}
    // Target expense ownership, scope, budget and authorization are server checked.
    return _reserve(SalesIntent(actorId:actorId,scopeId:listing,kind:'proceeds',
      targetId:draft.expenseId,key:newKey(),body:draft.toJson()));
  }
  Future<String> _reserve(SalesIntent proposed)async{
    _requireWrites();
    if(await pending(proposed.scopeId)!=null)throw StateError('Reconcile existing command first');
    final saved=await store.reserve(proposed);
    if(saved.actorId!=actorId||saved.scopeId!=proposed.scopeId||saved.kind!=proposed.kind||
      saved.targetId!=proposed.targetId||saved.key!=proposed.key||jsonEncode(saved.body)!=jsonEncode(proposed.body)){throw StateError('Existing command requires reconciliation');}
    return _send(saved);
  }
  Future<String> retry(SalesIntent reviewed)async{
    _requireWrites();
    await requireManager();
    final saved=await pending(reviewed.scopeId);
    if(saved==null||saved.actorId!=actorId||!sameSalesIntent(saved,reviewed))throw StateError('No matching intent');
    return _send(saved);
  }
  Future<String> _send(SalesIntent intent)async{
    _requireWrites();
    await requireManager();
    final path=intent.kind=='receipt'?'/api/v1/sales/${intent.targetId}/receipts':'/api/v1/expenses/${intent.targetId}/proceeds-utilizations';
    final r=await post(path,intent.body,idempotencyKey:intent.key);
    final id=salesId(r['id']);
    if(r['version'] is! int||r['status'] is! String||r['replayed'] is! bool)throw StateError('Unconfirmed command');
    await store.confirm(intent,id);return id;
  }
}
