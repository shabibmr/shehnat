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

  Future<List<RegistrationApplication>> create(String type) async {
    if (!const {'identity_kyc', 'manager_registration'}.contains(type)) {
      throw ArgumentError('Unsupported application type');
    }
    final existing = await applications();
    if (existing.any((a) => a.type == type &&
        const {'draft','returned','submitted','under_review','rejected','approved'}.contains(a.status))) {
      return existing;
    }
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

  Future<List<RegistrationApplication>> submitBroker(RegistrationApplication app,
      BrokerRegistrationDraft draft, ScannedEvidence evidence,
      {required bool acknowledged}) async {
    await post('/api/v1/me/manager-applications/${app.id}/submit',
        draft.payload(app, evidence, acknowledged: acknowledged));
    return applications();
  }

  Future<List<RegistrationApplication>> submitIdentity(RegistrationApplication app,
      IdentityDraft draft, ScannedEvidence photo, ScannedEvidence address,
      Json legal, Set<String> accepted) async {
    await post('/api/v1/me/applications/${app.id}/submit',
        draft.payload(app, photo, address, legal, accepted));
    return applications();
  }
}
