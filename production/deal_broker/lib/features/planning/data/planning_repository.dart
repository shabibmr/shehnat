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
  Future<PlanJson> detail(String id)=>api.get('/api/v1/me/listings/${planId(id)}');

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
    final result=await put('/api/v1/me/listings/${planId(id)}/plan',plan.toJson());
    return SavedPlan.fromJson(id,plan.version,result);
  }

  /// Submit exactly the reviewed server revision. No automatic retry of an
  /// ambiguous command; reload detail and reconcile before another attempt.
  Future<PlanJson> submit(SavedPlan saved) async {
    final current=await detail(saved.id);
    final row=current['listing'];
    if(row is! Map||row['id']!=saved.id||row['status']!='draft'||
        row['version']!=saved.version||row['current_revision']!=saved.revision) {
      throw StateError('Plan changed; reload and review');
    }
    final result=await post('/api/v1/me/listings/${saved.id}/submit',{'version':saved.version});
    if(result['status']!='in_review'||result['version']!=saved.version+1||
        result['approvalPendingIntegration']!=false)throw StateError('Submission not confirmed');
    planId(result['approvalRequestId']);
    return result;
  }
}
