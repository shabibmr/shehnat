import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';
import '../domain/listing_plan.dart';

typedef PlanWrite = Future<PlanJson> Function(String path, PlanJson body);

final class PlanningRepository {
  const PlanningRepository(this.api,{required this.post,required this.put});
  final BrokerApiClient api;
  final PlanWrite post,put;
  Future<PlanJson> options()=>api.get('/api/v1/meta/listing-options');
  bool get isCurrent=>api.session.isCurrent;
  Future<PlanJson> detail(String id)async{
    final d=await api.get('/api/v1/me/listings/${planId(id)}');
    if(d['listing'] is! Map||d['listing']['id']!=id)throw StateError('Listing mismatch');
    return d;
  }
  Future<void> requireWriter()async{
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['accountType']!='customer'||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||
      m['role']!='active'||m['profile'] is! Map||a['permissions'] is! List||!(a['permissions'] as List).contains('listing.create'))throw StateError('Permission required');
  }

  Future<String> uploadEvidence(String filename,Uint8List bytes) async {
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
    if(result['scanStatus']!='clean')throw StateError('Evidence scan not clean');
    return planId(result['documentVersionId']);
  }

  Future<SavedPlan> save(String id,ListingPlan plan) async {
    await requireWriter();
    final d=await detail(id),l=d['listing'] as Map;
    if(l['status']!='draft'||l['version']!=plan.version)throw StateError('Draft changed');
    final expected=plan.estimate(),payload=plan.toJson();
    final result=await put('/api/v1/me/listings/${planId(id)}/plan',payload);
    final saved=SavedPlan.fromJson(id,plan.version,result);
    if(!sameTotals(expected,saved.totals))throw StateError('Server totals differ; reload');
    await review(saved);
    return saved;
  }

  Future<PlanJson> review(SavedPlan saved)async{
    final d=await detail(saved.id),l=d['listing'] as Map,p=d['plan'];
    if(l['status']!='draft'||l['version']!=saved.version||l['current_revision']!=saved.revision||p is! Map||
      p['revision']!=saved.revision||p['funding_target_cents']!=saved.totals.target.toString()||
      p['expected_sale_cents']!=saved.totals.sale.toString()||p['cycle_days']!=saved.totals.cycle)throw StateError('Saved revision changed');
    return d;
  }
  /// Submit exactly the reviewed server revision. No automatic retry of an
  /// ambiguous command; reload detail and reconcile before another attempt.
  Future<PlanJson> submit(SavedPlan saved) async {
    await requireWriter();
    final current=await review(saved);
    final row=current['listing'];
    if(row is! Map||row['id']!=saved.id||row['status']!='draft'||
        row['version']!=saved.version||row['current_revision']!=saved.revision) {
      throw StateError('Plan changed; reload and review');
    }
    final PlanJson result;
    try{result=await post('/api/v1/me/listings/${saved.id}/submit',{'version':saved.version});}
    catch(_){
      final current=await detail(saved.id),l=current['listing'] as Map;
      if(l['current_revision']==saved.revision&&l['version']==saved.version+1&&l['status']=='in_review'){
        return {'status':'in_review','version':l['version'],'recoveredStatusOnly':true};
      }
      rethrow;
    }
    if(result['status']!='in_review'||result['version']!=saved.version+1||
        result['approvalPendingIntegration']!=false)throw StateError('Submission not confirmed');
    planId(result['approvalRequestId']);
    return result;
  }
}
