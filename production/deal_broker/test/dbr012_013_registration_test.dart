import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/broker_registration.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';
import 'support/onboarding_server.dart';

Map<String, String> individual({String? number}) => {
  'tradingName': ' Synthetic Trading ', 'activities': 'Spices import', 'years': '4', 'shipments': '12',
  'registrationNumber': ?number,
};

void main() {
  group('DBR-012 individual trader', () {
    test('valid individual details produce the exact manager submission payload', () {
      expect(validateTraderFields(individual(), countryId), isEmpty);
      final app = RegistrationApplication.fromJson({'id': appId, 'application_type': 'manager_registration',
        'status': 'draft', 'version': 2});
      final evidence = ScannedEvidence.fromJson('trading_profile', {'documentVersionId': versionId, 'scanStatus': 'clean'});
      final payload = individualDraft(individual(), countryId).payload(app, evidence, acknowledged: true);
      expect(payload, {
        'version': 2, 'tradingName': 'Synthetic Trading', 'registrationCountryId': countryId,
        'activities': 'Spices import', 'yearsOfExperience': 4, 'previousShipmentCount': 12,
        'documentVersionId': versionId, 'acknowledged': true,
      });
    });
    test('registration number is optional for individuals and sent when present', () {
      final app = RegistrationApplication.fromJson({'id': appId, 'application_type': 'manager_registration',
        'status': 'returned', 'version': 3});
      final evidence = ScannedEvidence.fromJson('trading_profile', {'documentVersionId': versionId, 'scanStatus': 'clean'});
      expect(individualDraft(individual(number: 'CR-1'), countryId).payload(app, evidence, acknowledged: true)['registrationNumber'], 'CR-1');
    });
    test('field limits match the backend schema', () {
      expect(validateTraderFields({...individual(), 'tradingName': 'x' * 201}, countryId), {TraderField.tradingName});
      expect(validateTraderFields({...individual(), 'activities': ''}, countryId), {TraderField.activities});
      expect(validateTraderFields({...individual(), 'years': '101'}, countryId), {TraderField.years});
      expect(validateTraderFields({...individual(), 'shipments': '-1'}, countryId), {TraderField.shipments});
      expect(validateTraderFields({...individual(), 'years': '2.5'}, countryId), {TraderField.years});
      expect(validateTraderFields(individual(), 'not-a-uuid'), {TraderField.registrationCountry});
      expect(validateTraderFields({...individual(), 'registrationNumber': 'x' * 101}, countryId), {TraderField.registrationNumber});
      expect(() => individualDraft({...individual(), 'years': ''}, countryId), throwsFormatException);
    });
  });

  group('DBR-013 trading company', () {
    Map<String, String> company() => {...individual(number: 'CR-1'), 'legalName': 'Synthetic LLC',
      'entityType': 'llc', 'signatoryName': 'A. Signatory', 'signatoryRole': 'Manager'};
    test('company requires legal entity, registration number and signatory', () {
      expect(validateTraderFields(company(), countryId, type: TraderType.company), isEmpty);
      expect(validateTraderFields(individual(), countryId, type: TraderType.company), {
        TraderField.registrationNumber, TraderField.legalName, TraderField.entityType,
        TraderField.signatoryName, TraderField.signatoryRole,
      });
      expect(validateTraderFields({...company(), 'entityType': 'trust_fund'}, countryId, type: TraderType.company),
          {TraderField.entityType});
    });
    test('company submission fails closed before any request', () async {
      expect(companySubmissionSupported, isFalse);
      final server = OnboardingServer()..consentAccepted = true;
      final repo = server.repository();
      final app = (await repo.applications()).single;
      final before = server.requests.length;
      final evidence = ScannedEvidence.fromJson('trading_profile', {'documentVersionId': versionId, 'scanStatus': 'clean'});
      await expectLater(repo.submitBroker(app, individualDraft(individual(), countryId), evidence,
          acknowledged: true, type: TraderType.company), throwsStateError);
      expect(server.requests.length, before);
    });
  });

  group('DB-011 save permitted progress', () {
    test('progress round-trips only known form fields', () {
      final p = RegistrationProgress(TraderType.company, {'tradingName': 'T', 'token': 'secret', 'entityType': 'llc'}, countryId);
      final back = RegistrationProgress.fromJson(p.toJson());
      expect(back.type, TraderType.company);
      expect(back.fields, {'tradingName': 'T', 'entityType': 'llc'});
      expect(back.countryId, countryId);
      expect(() => RegistrationProgress.fromJson({'type': 'individual', 'fields': {}, 'countryId': 'bad'}), throwsFormatException);
    });
    test('progress is saved per editable application and restored on load', () async {
      final store = MemoryProgressStore();
      final server = OnboardingServer();
      final repo = server.repository(progress: store);
      final app = (await repo.applications()).single;
      await repo.saveProgress(app, RegistrationProgress(TraderType.individual, individual(), countryId));
      final snapshot = await repo.load();
      expect(snapshot.progress?.fields['tradingName'], ' Synthetic Trading ');
      server.managerStatus = 'submitted';
      final submitted = (await repo.applications()).single;
      await expectLater(repo.saveProgress(submitted, RegistrationProgress(TraderType.individual, {}, null)), throwsStateError);
      expect((await repo.load()).progress, isNull);
    });
  });
}
