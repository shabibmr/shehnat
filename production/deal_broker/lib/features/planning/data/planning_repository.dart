import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';
import '../domain/listing_plan.dart';

typedef PlanWrite = Future<PlanJson> Function(String path, PlanJson body);

final class PlanningRepository {
  const PlanningRepository(this.api,{required this.post,required this.put,this.allowWrites=true,this.allowUpload=true,this.allowSubmit=true});
  final bool allowWrites,allowUpload,allowSubmit;
  final BrokerApiClient api;
  final PlanWrite post,put;
  Future<PlanJson> options({int templateOffset=0})async{
    final offset=planInt(templateOffset,0,100000);
    final data=await api.get(allowWrites?'/api/v1/meta/listing-options?templateOffset=$offset':'/api/v1/meta/listing-options');
    final page=decodePublishedStepPage(data['templatePage']);
    if(page!=null&&page.offset!=offset)throw StateError('Template options page changed');
    return data;
  }
  bool get isCurrent=>api.session.isCurrent;
  /// Active products from the owner's product master. Picking one is optional.
  Future<ProductPage> products(String search)async{
    final q=search.trim();
    final data=await api.get('/api/v1/meta/listing-products${q.isEmpty?'':'?q=${Uri.encodeQueryComponent(q)}'}');
    return ProductPage((data['items'] as List).map((v)=>ProductOption.fromJson(Map<String,dynamic>.from(v as Map))).toList(),data['hasMore']==true);
  }
  /// Active units from the owner's unit list, offered next to the typed unit.
  Future<List<String>> units()async{
    final data=await api.get('/api/v1/meta/listing-units');
    return (data['items'] as List).cast<String>();
  }
  /// Active ports of one country from the owner's port list.
  Future<List<PortOption>> ports(String countryId)async{
    final data=await api.get('/api/v1/meta/listing-ports?countryId=${planId(countryId)}');
    return (data['items'] as List).map((v)=>PortOption.fromJson(Map<String,dynamic>.from(v as Map))).toList();
  }
  Future<PlanJson> detail(String id)async{
    final d=await api.get('/api/v1/me/listings/${planId(id)}');
    if(d['listing'] is! Map||d['listing']['id']!=id)throw StateError('Listing mismatch');
    return d;
  }
  Future<void> requireWriter()async{
    if(!allowWrites)throw StateError('Batch 2 writes unavailable');
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['accountType']!='customer'||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||
      m['role']!='active'||m['profile'] is! Map||a['permissions'] is! List||!(a['permissions'] as List).contains('listing.create')) {throw StateError('Permission required');}
  }

  Future<String> uploadEvidence(String filename,Uint8List bytes) async {
    if(!allowUpload)throw StateError('Evidence upload unavailable');
    await requireWriter();
    final account=await api.get('/api/v1/me');
    if(!isCurrent||account['permissions'] is! List||!(account['permissions'] as List).contains('application.submit')){
      throw StateError('Evidence permission required');
    }
    if (filename.trim().isEmpty||filename.length>200||filename.contains('/')||
        filename.contains('\\')||bytes.isEmpty||bytes.length>5*1024*1024) {
      throw const FormatException('Invalid evidence');
    }
    final lower=filename.toLowerCase();
    final mime=lower.endsWith('.pdf')?'application/pdf':lower.endsWith('.png')?'image/png':
      lower.endsWith('.jpg')||lower.endsWith('.jpeg')?'image/jpeg':null;
    if(mime==null)throw const FormatException('Unsupported evidence type');
    final result=await post('/api/v1/me/documents',{'documentType':'listing_evidence',
      'filename':filename,'mimeType':mime,'base64':base64Encode(bytes)});
    if(!isCurrent||result['scanStatus']!='clean')throw StateError('Evidence scan not clean');
    planId(result['documentId']);
    return planId(result['documentVersionId']);
  }

  Future<SavedPlan> save(String id,ListingPlan plan) async {
    await requireWriter();
    final d=await detail(id),l=d['listing'] as Map;
    if(l['status']!='draft'||l['version']!=plan.version)throw StateError('Draft changed');
    requireEditablePlanShape(d);
    final expected=plan.estimate(),payload=plan.toJson();
    final result=await put('/api/v1/me/listings/${planId(id)}/plan',payload);
    if(!isCurrent)throw StateError('Session changed');
    final saved=SavedPlan.fromJson(id,plan.version,result);
    if(l['current_revision'] is! int||saved.revision!=(l['current_revision'] as int)+1)throw StateError('Save revision not confirmed');
    if(!sameTotals(expected,saved.totals))throw StateError('Server totals differ; reload');
    final confirmed=await review(saved);
    requireSavedTemplatePins(payload,confirmed);
    return saved;
  }

  Future<PlanJson> review(SavedPlan saved)async{
    final d=await detail(saved.id),l=d['listing'] as Map,p=d['plan'];
    if(l['status']!='draft'||l['version']!=saved.version||l['current_revision']!=saved.revision||p is! Map||
      p['revision']!=saved.revision||p['funding_target_cents']!=saved.totals.target.toString()||
      p['expected_sale_cents']!=saved.totals.sale.toString()||p['cycle_days']!=saved.totals.cycle) {throw StateError('Saved revision changed');}
    return d;
  }
  /// Submit exactly the reviewed server revision. No automatic retry of an
  /// ambiguous command; reload detail and reconcile before another attempt.
  Future<PlanJson> submit(SavedPlan saved) async {
    if(!allowSubmit)throw StateError('Submission unavailable');
    await requireWriter();
    final current=await review(saved);
    final row=current['listing'];
    if(row is! Map||row['id']!=saved.id||row['status']!='draft'||
        row['version']!=saved.version||row['current_revision']!=saved.revision) {
      throw StateError('Plan changed; reload and review');
    }
    // No success attribution after a lost response. The caller must
    // explicitly reload; a different device may have submitted this revision.
    final result=await post('/api/v1/me/listings/${saved.id}/submit',{'version':saved.version});
    if(!isCurrent||result['status']!='in_review'||result['version']!=saved.version+1||
        result['approvalPendingIntegration']!=false) {throw StateError('Submission not confirmed');}
    planId(result['approvalRequestId']);
    return result;
  }
}
