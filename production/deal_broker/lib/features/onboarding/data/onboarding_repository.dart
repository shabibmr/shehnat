import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';
import '../domain/registration.dart';

/// Inject the authenticated POST method from the auth workstream on integration.
/// This branch does not duplicate or bypass session and transport policy.
typedef RegistrationPost = Future<Json> Function(String path, Json body);

final class OnboardingRepository {
  const OnboardingRepository(this.api, this.post);
  final BrokerApiClient api;
  final RegistrationPost post;

  Future<List<RegistrationApplication>> applications() async {
    final result = await api.get('/api/v1/me/applications');
    return (result['items'] as List).map((e) =>
        RegistrationApplication.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<Json> profile() => api.get('/api/v1/me/manager-profile');
  Future<Json> identityProfile() => api.get('/api/v1/me/kyc/profile');
  Future<Json> legalDocuments() => api.get('/api/v1/me/kyc/legal-documents');
  Future<Json> countries() => api.get('/api/v1/meta/countries');
  Future<Json> recoverEvidence() => api.get('/api/v1/me/kyc/evidence');

  Future<OnboardingSnapshot> load() async {
    final apps=await applications();
    final identity=await identityProfile();
    final manager=await profile();
    final legal=await legalDocuments();
    final countriesResult=await countries();
    final recovered=await recoverEvidence();
    return OnboardingSnapshot(apps,manager,identity,legal,
      (countriesResult['items'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(),
      (recovered['items'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList());
  }

  Future<List<RegistrationApplication>> create(String type) async {
    if (!const {'identity_kyc', 'manager_registration'}.contains(type)) {
      throw ArgumentError('Unsupported application type');
    }
    final existing = await applications();
    if (existing.any((a) => a.type == type &&
        const {'draft','returned','submitted','under_review','rejected','approved'}.contains(a.status))) {
      return existing;
    }
    final identity=await identityProfile();
    if(type=='manager_registration'&&identity['kycStatus']!='approved')throw StateError('Approved KYC required');
    if(type=='identity_kyc'&&const {'approved','expired'}.contains(identity['kycStatus']))throw StateError('Identity reuse or renewal required');
    try {
      await post('/api/v1/me/applications', {'applicationType': type});
    } on ApiFailure catch (e) {
      if (e.status != 409) rethrow;
    }
    return applications();
  }

  Future<ScannedEvidence> upload(String type, String filename, Uint8List bytes) async {
    if (!const {'photo_id','proof_of_address','trading_profile'}.contains(type) ||
        bytes.isEmpty || bytes.length > 5 * 1024 * 1024 ||
        filename.trim().isEmpty || filename.length > 200 ||
        filename.contains('/') || filename.contains('\\')) {
      throw ArgumentError('Invalid evidence');
    }
    final lower = filename.toLowerCase();
    final mime = lower.endsWith('.pdf') ? 'application/pdf' :
        lower.endsWith('.png') ? 'image/png' :
        lower.endsWith('.jpg') || lower.endsWith('.jpeg') ? 'image/jpeg' : null;
    if (mime == null) throw ArgumentError('Unsupported file type');
    final result = await post('/api/v1/me/documents', {
      'documentType': type, 'filename': filename, 'mimeType': mime,
      'base64': base64Encode(bytes),
    });
    return ScannedEvidence.fromJson(type, result);
  }

  Future<List<RegistrationApplication>> _submit(RegistrationApplication app,String path,Json body)async{
    final fresh=await applications();
    final current=fresh.singleWhere((a)=>a.id==app.id);
    if(!current.editable||current.version!=app.version||current.type!=app.type)throw StateError('Application changed; refresh');
    try{
      final result=await post(path,body);
      if(result['applicationId']!=app.id||result['version']!=app.version+1||result['status']!='submitted')throw StateError('Submission not confirmed');
    }catch(_){
      // Never replay a mutation automatically. Read authoritative state first.
      final recovered=await applications();
      final row=recovered.singleWhere((a)=>a.id==app.id);
      if(row.version>app.version&&const {'submitted','under_review','approved'}.contains(row.status))return recovered;
      rethrow;
    }
    return applications();
  }
  Future<List<RegistrationApplication>> submitBroker(RegistrationApplication app,
      BrokerRegistrationDraft draft, ScannedEvidence evidence,{required bool acknowledged}) async{
    final identity=await identityProfile();
    if(identity['kycStatus']!='approved')throw StateError('Approved KYC required');
    return _submit(app,'/api/v1/me/manager-applications/${app.id}/submit',draft.payload(app,evidence,acknowledged:acknowledged));
  }
  Future<List<RegistrationApplication>> submitIdentity(RegistrationApplication app,
      IdentityDraft draft,ScannedEvidence photo,ScannedEvidence address,Json legal,Set<String> accepted)async{
    final current=await legalDocuments();
    return _submit(app,'/api/v1/me/applications/${app.id}/submit',draft.payload(app,photo,address,current,accepted));
  }
}
