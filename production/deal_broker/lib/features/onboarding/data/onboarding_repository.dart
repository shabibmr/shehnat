import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';
import '../../../core/config.dart';
import '../domain/broker_registration.dart';
import '../domain/evidence_upload.dart';
import '../domain/identity_verification.dart';
import 'registration_progress_store.dart';
import '../domain/registration.dart';

/// Inject the authenticated POST method from the auth workstream on integration.
/// This branch does not duplicate or bypass session and transport policy.
typedef RegistrationPost = Future<Json> Function(String path, Json body);

final class OnboardingRepository {
  const OnboardingRepository(this.api, this.post,
      {this.progress = const NoRegistrationProgressStore(), this.agreementCode = AppConfig.dealBrokerAgreementCode});
  final BrokerApiClient api;
  final RegistrationPost post;
  final RegistrationProgressStore progress;
  final String agreementCode;

  Future<List<RegistrationApplication>> applications() async {
    final result = await api.get('/api/v1/me/applications');
    return (result['items'] as List).map((e) =>
        RegistrationApplication.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<IdentityReview> identityReview(RegistrationApplication application) async {
    if (application.type != 'identity_kyc') {
      throw ArgumentError('Identity application required');
    }
    final detail = await api.get('/api/v1/me/kyc/applications/${application.id}');
    return IdentityReview.fromJson(application, detail);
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
    final countryRows=(countriesResult['items'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
    final evidence=(recovered['items'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
    final snapshot=OnboardingSnapshot(apps,manager,identity,legal,countryRows,evidence);
    final application=snapshot.application('identity_kyc');
    final review=application==null?null:await identityReview(application);
    final agreement=await brokerAgreement();
    final consent=agreement==null?null:await agreementConsent();
    final managerApp=snapshot.application('manager_registration');
    RegistrationProgress? saved;
    if(managerApp!=null&&managerApp.editable){
      try{saved=await progress.read(managerApp.id);}catch(_){saved=null;}
    }
    return OnboardingSnapshot(apps,manager,identity,legal,countryRows,evidence,identityReview:review,
      agreement:agreement,agreementConsent:consent,progress:saved);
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
    // DBR-011: never create a second identity application or party. Approved
    // KYC is reused; expired KYC needs the (not yet available) renewal contract.
    if(type=='identity_kyc'&&planIdentityVerification(kycStatus:identity['kycStatus'],
        application:existing.where((a)=>a.type=='identity_kyc'&&a.status!='withdrawn').firstOrNull)!=IdentityVerificationStage.start){
      throw StateError('Identity reuse or renewal required');
    }
    try {
      await post('/api/v1/me/applications', {'applicationType': type});
    } on ApiFailure catch (e) {
      if (e.status != 409) rethrow;
    }
    return applications();
  }

  /// DBR-014: private, owner-scoped upload. The server validates the file
  /// signature, scans it synchronously and returns a clean document version.
  /// Failures are classified; nothing is retried automatically.
  Future<ScannedEvidence> upload(String type, String filename, Uint8List bytes) async {
    final mime = validateEvidenceFile(type, filename, bytes.length);
    try {
      final result = await post('/api/v1/me/documents', {
        'documentType': type, 'filename': filename, 'mimeType': mime,
        'base64': base64Encode(bytes),
      });
      return ScannedEvidence.fromJson(type, result, filename: filename);
    } catch (error) {
      throw EvidenceUploadException(evidenceFailureFor(error));
    }
  }

  /// Effective Deal Broker agreement, or null when no approved agreement code
  /// is configured or no revision is published (fail closed).
  Future<BrokerAgreement?> brokerAgreement() async {
    final code = agreementCode;
    if (!agreementCodePattern.hasMatch(code)) return null;
    try {
      return BrokerAgreement.fromJson(await api.get('/api/v1/legal/$code?locale=en'), code);
    } on ApiFailure catch (e) {
      if (e.status == 404 || e.status == 503) return null;
      rethrow;
    }
  }

  Future<AgreementConsent?> agreementConsent() async {
    final code = agreementCode;
    if (!agreementCodePattern.hasMatch(code)) return null;
    try {
      return AgreementConsent.fromJson(await api.get('/api/v1/me/consents/$code?locale=en'));
    } on ApiFailure catch (e) {
      if (e.status == 404 || e.status == 503) return null;
      rethrow;
    }
  }

  /// Versioned, duplicate-safe acceptance: one idempotency key per agreement
  /// revision, receipt bound to the exact document id and content hash, then
  /// confirmed by an authoritative re-read.
  Future<AgreementConsent> acceptAgreement(BrokerAgreement agreement) async {
    final current = await brokerAgreement();
    if (current == null || current.id != agreement.id || current.contentHash != agreement.contentHash) {
      throw StateError('Agreement revision changed; review again');
    }
    final receipt = await api.post('/api/v1/me/consents',
        {'legalDocumentId': agreement.id, 'contentHash': agreement.contentHash},
        idempotencyKey: 'dbr-agreement:${agreement.id}');
    ConsentReceipt.fromJson(receipt, agreement);
    final consent = await agreementConsent();
    if (consent == null || !consent.confirms(agreement)) throw StateError('Agreement acceptance not confirmed');
    return consent;
  }

  Future<RegistrationProgress?> savedProgress(String applicationId) => progress.read(applicationId);
  Future<void> saveProgress(RegistrationApplication app, RegistrationProgress value) async {
    if (app.type != 'manager_registration' || !app.editable) throw StateError('Registration not editable');
    await progress.write(app.id, value);
  }

  Future<List<RegistrationApplication>> _submit(RegistrationApplication app,String path,Json body,{void Function(Json)? receipt})async{
    final fresh=await applications();
    final current=fresh.singleWhere((a)=>a.id==app.id);
    if(!current.editable||current.version!=app.version||current.type!=app.type)throw StateError('Application changed; refresh');
    try{
      final result=await post(path,body);
      if(result['applicationId']!=app.id||result['version']!=app.version+1||result['status']!='submitted')throw StateError('Submission not confirmed');
      receipt?.call(result);
    }catch(_){
      // A later version may have been submitted by another device. Do not
      // attribute it to this request without a matching immutable receipt.
      // The BLoC requires explicit refresh and does not replay the mutation.
      rethrow;
    }
    return applications();
  }
  /// DBR-012/015: individual trader submission. Requires approved KYC (server
  /// enforced), a clean trading_profile version, explicit declaration and an
  /// accepted, currently effective Deal Broker agreement. Version-checked by
  /// the server, so a replay can never create a second submission.
  Future<List<RegistrationApplication>> submitBroker(RegistrationApplication app,
      BrokerRegistrationDraft draft, ScannedEvidence evidence,
      {required bool acknowledged, TraderType type = TraderType.individual}) async {
    if (type != TraderType.individual) {
      throw StateError('Company registration contract unavailable');
    }
    if (!agreementCodePattern.hasMatch(agreementCode)) {
      throw StateError('Approved Deal Broker agreement required');
    }
    final payload = draft.payload(app, evidence, acknowledged: acknowledged);
    final agreement = await brokerAgreement();
    final consent = await agreementConsent();
    if (agreement == null || consent == null || !consent.confirms(agreement)) {
      throw StateError('Accept the current Deal Broker agreement first');
    }
    final result = await _submit(app, '/api/v1/me/manager-applications/${app.id}/submit', payload,
        receipt: (json) => ManagerSubmissionReceipt.fromJson(json, app));
    await progress.clear(app.id);
    return result;
  }
  Future<List<RegistrationApplication>> submitIdentity(RegistrationApplication app,
      IdentityDraft draft,ScannedEvidence photo,ScannedEvidence address,Json legal,Set<String> accepted)async{
    final current=await legalDocuments();
    return _submit(app,'/api/v1/me/applications/${app.id}/submit',draft.payload(app,photo,address,current,accepted));
  }
}
