import 'dart:convert';
import 'dart:typed_data';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/registration/legal_documents.dart';
import '../domain/kyc_data.dart';
import '../domain/kyc_renewal.dart';

class KycRepository {
  KycRepository(this.api);
  final InvestorApi api;
  Future<KycSnapshot> load() async {
    final results = await Future.wait([api.applications(),api.countries(),api.legalDocuments(),api.kycProfile(),api.recoverKycEvidence()]);
    final apps = KycApplication.listFromJson(results[0]).where((a)=>a.applicationType=='identity_kyc').toList();
    // The backend guarantees at most one open identity application. Prefer it
    // over older terminal history; never open a second draft automatically.
    // The read contract orders history newest first (migration 043). A sort
    // with equal priorities need not preserve that ordering in Dart.
    final unresolved=apps.where(_unresolved).toList();
    if(unresolved.length>1 || apps.map((a)=>a.id).toSet().length!=apps.length) {
      throw StateError('Ambiguous identity application history');
    }
    final ordered=List<KycApplication>.unmodifiable([
      ...unresolved, ...apps.where((a)=>!_unresolved(a)),
    ]);
    final countries = (results[1]['items'] as List).map((c) =>
      KycCountry(c['id'] as String,c['name'] as String)).toList(growable:false);
    final recovered = <KycEvidence>[];
    for(final item in results[4]['items'] as List) {
      final type=item['documentType'];
      final id=item['documentVersionId'];
      final name=item['filename'];
      if(item['scanStatus']=='clean' && const {'photo_id','proof_of_address'}.contains(type) &&
          id is String && id.isNotEmpty && name is String && name.isNotEmpty) {
        recovered.add(KycEvidence(type as String,id,name));
      }
    }
    return KycSnapshot(ordered,countries,LegalDocuments.fromJson(results[2]),results[3],recovered:List.unmodifiable(recovered));
  }
  bool _unresolved(KycApplication a) => const {'draft','returned','submitted','under_review','rejected','pending'}.contains(a.status);
  Future<KycSnapshot> create() async {
    try { await api.createApplication('identity_kyc'); }
    on ApiException catch(e) { if(e.code!='open_application_exists') rethrow; }
    return load();
  }
  Future<KycEvidence> upload(String type,String filename,Uint8List bytes) async {
    if (!const {'photo_id','proof_of_address'}.contains(type) || bytes.isEmpty ||
        bytes.length>5*1024*1024 || filename.isEmpty || filename.length>200) {
      throw ArgumentError('Invalid evidence');
    }
    final lower=filename.toLowerCase();
    final mime=lower.endsWith('.pdf')?'application/pdf':
      lower.endsWith('.png')?'image/png':
      lower.endsWith('.jpeg')||lower.endsWith('.jpg')?'image/jpeg':null;
    if(mime==null) throw ArgumentError('Unsupported file type');
    final result=await api.uploadDocument({'documentType':type,'filename':filename,
      'mimeType':mime,'base64':base64Encode(bytes)});
    final id=result['documentVersionId'];
    if(result['scanStatus']!='clean'||id is! String||id.isEmpty) throw StateError('Evidence not verified');
    return KycEvidence(type,id,filename);
  }
  Future<void> submit(String id,Map<String,dynamic> body) async {
    final result=await api.submitKyc(id,body);
    if(result['applicationId']!=id||result['status']!='submitted'||
        result['version'] is! int||result['version']!=((body['version'] as int)+1)) {
      throw StateError('Unconfirmed submission');
    }
  }
  Future<KycRenewal> renewal() async=>KycRenewal.fromJson(await api.kycRenewal());
  Future<void> submitRenewal(Map<String,dynamic> body) async {
    final result=await api.submitKycRenewal(body);
    if(result['status']!='submitted') throw StateError('Unconfirmed submission');
  }
}
