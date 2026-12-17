import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/data/onboarding_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/data/registration_progress_store.dart';

const appId = '11111111-1111-1111-1111-111111111111';
const countryId = '22222222-2222-2222-2222-222222222222';
const docId = '33333333-3333-3333-3333-333333333333';
const versionId = '44444444-4444-4444-4444-444444444444';
const approvalId = '55555555-5555-5555-5555-555555555555';
const consentId = '66666666-6666-6666-6666-666666666666';
const agreementCode = 'deal_broker_agreement_synthetic';
final hash = 'a' * 64;

final class MemoryProgressStore implements RegistrationProgressStore {
  final saved = <String, RegistrationProgress>{};
  @override Future<RegistrationProgress?> read(String id) async => saved[id];
  @override Future<void> write(String id, RegistrationProgress p) async => saved[id] = p;
  @override Future<void> clear(String id) async => saved.remove(id);
}

/// Synthetic own-account onboarding backend served by path; no real data.
final class OnboardingServer {
  String managerStatus = 'draft';
  int managerVersion = 2;
  String? role;
  bool agreementPublished = true;
  bool consentAccepted = false;
  int consentRevision = 1;
  String receiptHash = 'a' * 64;
  Map<String, Object?>? submitResponse;
  int submitStatus = 200;
  Map<String, Object?> uploadResponse = {'documentId': docId, 'documentVersionId': versionId, 'scanStatus': 'clean'};
  int uploadStatus = 201;
  String uploadCode = 'request_failed';
  final requests = <http.Request>[];
  int count(String method, String pathPart) =>
      requests.where((r) => r.method == method && r.url.path.contains(pathPart)).length;

  http.Response _j(Object body, [int status = 200]) => http.Response(jsonEncode(body), status);

  http.Client client() => MockClient((r) async {
    requests.add(r);
    final path = r.url.path;
    if (r.method == 'GET') {
      switch (path) {
        case '/api/v1/me/applications':
          return _j({'items': [
            {'id': appId, 'application_type': 'manager_registration', 'status': managerStatus,
             'version': managerVersion, 'current_revision': managerVersion - 2 < 0 ? 0 : managerVersion - 2,
             'decision_reason': managerStatus == 'returned' ? 'Add evidence' : null},
          ]});
        case '/api/v1/me/kyc/profile': return _j({'kycStatus': 'approved'});
        case '/api/v1/me/manager-profile': return _j({'role': role, 'profile': null});
        case '/api/v1/me/kyc/legal-documents': return _j({'items': [], 'ready': true});
        case '/api/v1/meta/countries': return _j({'items': [{'id': countryId, 'name': 'Synthetic'}]});
        case '/api/v1/me/kyc/evidence': return _j({'items': []});
        case '/api/v1/legal/$agreementCode':
          if (!agreementPublished) return _j({'code': 'not_found'}, 404);
          return _j({'id': docId, 'code': agreementCode, 'locale': 'en', 'revision': 1,
            'title': 'Deal Broker agreement', 'body': 'Synthetic agreement text', 'contentHash': 'a' * 64,
            'effectiveFrom': '2026-12-01T00:00:00Z'});
        case '/api/v1/me/consents/$agreementCode':
          if (!agreementPublished) return _j({'code': 'not_found'}, 404);
          return _j({'legalDocumentId': docId, 'code': agreementCode, 'locale': 'en', 'revision': consentRevision,
            'contentHash': 'a' * 64, 'accepted': consentAccepted, 'acceptedAt': consentAccepted ? '2026-12-17T00:00:00Z' : null});
      }
    } else if (r.method == 'POST') {
      if (path == '/api/v1/me/consents') {
        consentAccepted = true;
        return _j({'id': consentId, 'legalDocumentId': docId, 'contentHash': receiptHash, 'acceptedAt': '2026-12-17T00:00:00Z'});
      }
      if (path == '/api/v1/me/documents') {
        return uploadStatus == 201 ? _j(uploadResponse, 201) : _j({'code': uploadCode}, uploadStatus);
      }
      if (path == '/api/v1/me/manager-applications/$appId/submit') {
        if (submitStatus != 200) return _j({'code': 'invalid_application_state'}, submitStatus);
        final body = jsonDecode(r.body) as Map;
        if (body['version'] != managerVersion) return _j({'code': 'invalid_application_state'}, 409);
        final response = submitResponse ?? {'applicationId': appId, 'revision': 1, 'approvalRequestId': approvalId,
          'status': 'submitted', 'version': managerVersion + 1};
        managerStatus = 'submitted';
        managerVersion++;
        return _j(response);
      }
    }
    return _j({'code': 'not_found'}, 404);
  });

  OnboardingRepository repository({String code = agreementCode, RegistrationProgressStore? progress}) {
    final api = BrokerApiClient('https://example.test', SessionLease(() async => 'synthetic'), client());
    return OnboardingRepository(api, (path, body) => api.post(path, body), agreementCode: code,
        progress: progress ?? MemoryProgressStore());
  }
}
