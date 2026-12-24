import 'broker_registration.dart';

typedef Json = Map<String, dynamic>;

String requireUuid(Object? value) {
  if (value is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value)) {
    throw const FormatException('Invalid identifier');
  }
  return value;
}

String requiredText(String value, int max) {
  final text = value.trim();
  if (text.isEmpty || text.length > max) throw const FormatException('Invalid field');
  return text;
}

final class RegistrationApplication {
  RegistrationApplication.fromJson(Json json)
      : id = requireUuid(json['id']),
        type = json['application_type'] as String,
        status = json['status'] as String,
        version = json['version'] as int,
        reason = json['decision_reason'] as String?,
        revision = json['current_revision'] as int? {
    if (version < 1 || (revision != null && revision! < 0)) throw const FormatException('Invalid version');
  }
  final String id, type, status;
  final int version;
  /// Immutable submitted revision count (own_registration_states.current_revision).
  final int? revision;
  final String? reason;
  bool get editable => status == 'draft' || status == 'returned';
  bool get finalRejection => status == 'rejected';
}

/// An authoritative, own-account KYC approval snapshot for the listed version.
final class IdentityReview {
  IdentityReview.fromJson(RegistrationApplication application, Json json)
      : revision = json['revision'] as int?,
        approvalStatus = json['approvalStatus'] as String?,
        decisionReason = json['decisionReason'] as String?,
        submittedAt = json['submittedAt'] == null
            ? null : DateTime.parse(json['submittedAt'] as String) {
    if (application.type != 'identity_kyc' || json['id'] != application.id ||
        json['version'] != application.version || json['status'] != application.status ||
        decisionReason != application.reason || (revision != null && revision! < 0)) {
      throw StateError('Application changed; refresh');
    }
  }
  final int? revision;
  final String? approvalStatus, decisionReason;
  final DateTime? submittedAt;
}

final class ScannedEvidence {
  ScannedEvidence.fromJson(this.type, Json result, {this.filename})
      : versionId = requireUuid(result['documentVersionId']) {
    if (result['scanStatus'] != 'clean') throw StateError('Evidence not verified');
  }
  final String type, versionId;
  final String? filename;
}

final class BrokerRegistrationDraft {
  const BrokerRegistrationDraft({
    required this.tradingName, required this.countryId,
    required this.activities, required this.years, required this.shipments,
    this.registrationNumber,
  });
  final String tradingName, countryId, activities;
  final String? registrationNumber;
  final int years, shipments;

  Json payload(RegistrationApplication app, ScannedEvidence evidence,
      {required bool acknowledged}) {
    if (!app.editable || app.type != 'manager_registration' ||
        !acknowledged || evidence.type != 'trading_profile' ||
        years < 0 || years > 100 || shipments < 0 || shipments > 100000) {
      throw StateError('Registration not ready');
    }
    return {
      'version': app.version,
      'tradingName': requiredText(tradingName, 200),
      'registrationCountryId': requireUuid(countryId),
      if (registrationNumber != null && registrationNumber!.trim().isNotEmpty)
        'registrationNumber': requiredText(registrationNumber!, 100),
      'activities': requiredText(activities, 1500),
      'yearsOfExperience': years,
      'previousShipmentCount': shipments,
      'documentVersionId': evidence.versionId,
      'acknowledged': true,
    };
  }
}

final class IdentityDraft {
  const IdentityDraft(this.fields, this.nationality, this.residence, this.idType);
  final Map<String, String> fields;
  final String nationality, residence, idType;

  Json payload(RegistrationApplication app, ScannedEvidence photo,
      ScannedEvidence address, Json legal, Set<String> accepted) {
    if (!app.editable || app.type != 'identity_kyc' ||
        photo.type != 'photo_id' || address.type != 'proof_of_address' ||
        photo.versionId == address.versionId || legal['ready'] != true) {
      throw StateError('Identity application not ready');
    }
    final docs = (legal['items'] as List).cast<Map<String, dynamic>>();
    final ids = docs.map((d) => requireUuid(d['id'])).toSet();
    if (docs.length != 2 || ids.length != 2 ||
        !docs.map((d) => d['code']).toSet().containsAll({'terms_of_service', 'privacy_notice'}) ||
        docs.any((d) => d['body'] is! String || (d['body'] as String).trim().isEmpty) ||
        accepted.length != 2 || !accepted.containsAll(ids)) {
      throw StateError('Review current legal documents');
    }
    String field(String key, int max) => requiredText(fields[key] ?? '', max);
    final mobile = field('mobile', 16);
    final dob = field('dateOfBirth', 10);
    final date = DateTime.tryParse(dob);
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(mobile) ||
        date == null || date.toIso8601String().substring(0, 10) != dob ||
        !adultAt(date, DateTime.now()) ||
        !const {'passport','national_id','drivers_licence','residence_permit'}.contains(idType)) {
      throw const FormatException('Invalid identity fields');
    }
    return {
      'version': app.version, 'firstName': field('firstName', 100),
      'lastName': field('lastName', 100), 'mobile': mobile, 'dateOfBirth': dob,
      'nationalityId': requireUuid(nationality), 'residenceId': requireUuid(residence),
      'occupation': field('occupation', 200), 'sourceOfFunds': field('sourceOfFunds', 200),
      'idType': idType, 'idNumber': field('idNumber', 200),
      'address': {'line1': field('line1', 250), 'city': field('city', 100),
        for(final e in {'line2':250,'region':100,'postalCode':20}.entries)
          if((fields[e.key]??'').trim().isNotEmpty)e.key:field(e.key,e.value)},
      'legalDocumentIds': ids.toList(), 'documentVersionIds': [photo.versionId, address.versionId],
      'acknowledged': true,
    };
  }
}

bool adultAt(DateTime birth,DateTime now){
  final age=now.year-birth.year-((now.month<birth.month||(now.month==birth.month&&now.day<birth.day))?1:0);
  return age>=18;
}
/// The manager profile read returns USD cents, not dollars. Never round a
/// floating point value or infer a used/available limit from this field.
String? approvedExposureUsd(Object? value) {
  final String cents;
  if (value is String) {
    cents = value;
  } else if (value is int && value >= 0 && value <= 9007199254740991) {
    cents = value.toString();
  } else {
    return null;
  }
  if (!RegExp(r'^[0-9]{1,18}$').hasMatch(cents)) {
    return null;
  }
  final amount = BigInt.parse(cents);
  if (amount == BigInt.zero) {
    return null;
  }
  final hundred = BigInt.from(100);
  return 'USD ${amount ~/ hundred}.${(amount % hundred).toString().padLeft(2, '0')}';
}

final class OnboardingSnapshot {
  OnboardingSnapshot(this.apps,this.profile,this.identity,this.legal,this.countries,this.recovered,
    {this.identityReview,this.agreement,this.agreementConsent,this.progress});
  final IdentityReview? identityReview;
  /// Effective Deal Broker agreement, or null when none is configured/published.
  final BrokerAgreement? agreement;
  final AgreementConsent? agreementConsent;
  /// Locally saved trading form progress for the manager application.
  final RegistrationProgress? progress;
  bool get agreementAccepted=>agreement!=null&&agreementConsent?.confirms(agreement!)==true;
  OnboardingSnapshot withConsent(AgreementConsent consent)=>OnboardingSnapshot(apps,profile,identity,legal,countries,recovered,
    identityReview:identityReview,agreement:agreement,agreementConsent:consent,progress:progress);
  OnboardingSnapshot withProgress(RegistrationProgress? value)=>OnboardingSnapshot(apps,profile,identity,legal,countries,recovered,
    identityReview:identityReview,agreement:agreement,agreementConsent:agreementConsent,progress:value);
  final List<RegistrationApplication> apps;
  final Json profile,identity,legal;
  final List<Json> countries,recovered;
  RegistrationApplication? application(String type){
    final matching=apps.where((a)=>a.type==type&&a.status!='withdrawn').toList();
    final active=matching.where((a)=>a.status!='approved').toList();
    if(active.length>1)throw StateError('Ambiguous application state');
    return active.isNotEmpty?active.single:matching.firstOrNull;
  }
  bool get identityApproved=>identity['kycStatus']=='approved';
  bool get identityExpired=>identity['kycStatus']=='expired';
}
