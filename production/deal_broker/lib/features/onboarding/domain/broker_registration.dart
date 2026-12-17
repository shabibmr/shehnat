import 'registration.dart';

/// DBR-012/013: trader type. Only the individual path has a backend submission
/// contract (POST /api/v1/me/manager-applications/:id/submit). That body is
/// closed (additionalProperties: false) and carries no legal-entity, signatory
/// or company-evidence fields, so a company cannot be submitted truthfully yet.
enum TraderType { individual, company }

const companySubmissionSupported = false;

/// Field-level validation matching the manager submission schema.
enum TraderField { tradingName, registrationCountry, registrationNumber, activities, years, shipments,
  legalName, entityType, signatoryName, signatoryRole }

final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
bool _text(String? v, int max, {bool optional = false}) {
  final t = (v ?? '').trim();
  return t.isEmpty ? optional : t.length <= max;
}

/// Returns the invalid fields of an individual (or company) trading draft.
Set<TraderField> validateTraderFields(Map<String, String> fields, String? countryId,
    {TraderType type = TraderType.individual}) {
  final errors = <TraderField>{};
  if (!_text(fields['tradingName'], 200)) errors.add(TraderField.tradingName);
  if (countryId == null || !_uuid.hasMatch(countryId)) errors.add(TraderField.registrationCountry);
  if (!_text(fields['registrationNumber'], 100, optional: type == TraderType.individual)) {
    errors.add(TraderField.registrationNumber);
  }
  if (!_text(fields['activities'], 1500)) errors.add(TraderField.activities);
  final years = int.tryParse((fields['years'] ?? '').trim());
  if (years == null || years < 0 || years > 100) errors.add(TraderField.years);
  final shipments = int.tryParse((fields['shipments'] ?? '').trim());
  if (shipments == null || shipments < 0 || shipments > 100000) errors.add(TraderField.shipments);
  if (type == TraderType.company) {
    if (!_text(fields['legalName'], 200)) errors.add(TraderField.legalName);
    if (!const {'llc', 'sole_establishment', 'partnership', 'corporation', 'other'}.contains(fields['entityType'])) {
      errors.add(TraderField.entityType);
    }
    if (!_text(fields['signatoryName'], 200)) errors.add(TraderField.signatoryName);
    if (!_text(fields['signatoryRole'], 100)) errors.add(TraderField.signatoryRole);
  }
  return errors;
}

/// Builds the individual draft once every field is valid.
BrokerRegistrationDraft individualDraft(Map<String, String> fields, String countryId) {
  if (validateTraderFields(fields, countryId).isNotEmpty) throw const FormatException('Invalid trading details');
  final number = (fields['registrationNumber'] ?? '').trim();
  return BrokerRegistrationDraft(
    tradingName: fields['tradingName']!.trim(), countryId: countryId,
    activities: fields['activities']!.trim(), years: int.parse(fields['years']!.trim()),
    shipments: int.parse(fields['shipments']!.trim()),
    registrationNumber: number.isEmpty ? null : number,
  );
}

final _hash = RegExp(r'^[0-9a-f]{64}$');
/// Agreement codes must also satisfy the API client's path segment rule.
final agreementCodePattern = RegExp(r'^[A-Za-z0-9_-]{1,80}$');

/// Currently effective Deal Broker agreement (GET /api/v1/legal/:code).
final class BrokerAgreement {
  BrokerAgreement.fromJson(Json json, String expectedCode)
      : id = requireUuid(json['id']),
        code = json['code'] as String,
        locale = json['locale'] as String,
        revision = json['revision'] as int,
        title = json['title'] as String,
        body = json['body'] as String,
        contentHash = json['contentHash'] as String {
    if (code != expectedCode || revision < 1 || title.trim().isEmpty || body.trim().isEmpty ||
        !_hash.hasMatch(contentHash)) {
      throw const FormatException('Invalid agreement');
    }
  }
  final String id, code, locale, title, body, contentHash;
  final int revision;
}

/// Own consent status for the effective revision (GET /api/v1/me/consents/:code).
final class AgreementConsent {
  AgreementConsent.fromJson(Json json)
      : legalDocumentId = requireUuid(json['legalDocumentId']),
        revision = json['revision'] as int,
        contentHash = json['contentHash'] as String,
        accepted = json['accepted'] == true;
  final String legalDocumentId, contentHash;
  final int revision;
  final bool accepted;
  /// True only for an acceptance of exactly this agreement revision and text.
  bool confirms(BrokerAgreement agreement) => accepted && legalDocumentId == agreement.id &&
      revision == agreement.revision && contentHash == agreement.contentHash;
}

/// Receipt of POST /api/v1/me/consents bound to the requested revision.
final class ConsentReceipt {
  ConsentReceipt.fromJson(Json json, BrokerAgreement agreement)
      : id = requireUuid(json['id']),
        acceptedAt = DateTime.parse(json['acceptedAt'] as String) {
    if ((json['legalDocumentId'] as String?)?.toLowerCase() != agreement.id.toLowerCase() ||
        json['contentHash'] != agreement.contentHash) {
      throw StateError('Consent receipt does not match the agreement');
    }
  }
  final String id;
  final DateTime acceptedAt;
}

/// Immutable receipt of a manager registration submission.
final class ManagerSubmissionReceipt {
  ManagerSubmissionReceipt.fromJson(Json json, RegistrationApplication app)
      : revision = json['revision'] as int,
        approvalRequestId = requireUuid(json['approvalRequestId']) {
    if (json['applicationId'] != app.id || json['version'] != app.version + 1 ||
        json['status'] != 'submitted' || revision < 1) {
      throw StateError('Submission not confirmed');
    }
  }
  final int revision;
  final String approvalRequestId;
}

/// DBR-015 registration progress as shown to the broker.
enum RegistrationStage { notStarted, draft, pendingReview, underReview, returned, rejected,
  approvedAwaitingActivation, active }

final class RegistrationTracking {
  const RegistrationTracking._(this.stage, this.application);
  factory RegistrationTracking.of(RegistrationApplication? application, Object? role) {
    if (role == 'active') return RegistrationTracking._(RegistrationStage.active, application);
    if (application == null) return const RegistrationTracking._(RegistrationStage.notStarted, null);
    if (application.type != 'manager_registration') throw ArgumentError('Manager registration required');
    return RegistrationTracking._(switch (application.status) {
      'draft' => RegistrationStage.draft,
      'submitted' => RegistrationStage.pendingReview,
      'under_review' => RegistrationStage.underReview,
      'returned' => RegistrationStage.returned,
      'rejected' => RegistrationStage.rejected,
      'approved' => RegistrationStage.approvedAwaitingActivation,
      _ => throw StateError('Unknown registration status'),
    }, application);
  }
  final RegistrationStage stage;
  final RegistrationApplication? application;
  String? get reason => application?.reason;
  int? get revision => application?.revision;
  /// Only draft and returned applications may be (re)submitted; rejection is final.
  bool get canSubmit => stage == RegistrationStage.draft || stage == RegistrationStage.returned;
}

/// Saved, not yet submitted trading form progress (DB-011 "save permitted
/// progress"). The backend has no draft-update command for manager fields, so
/// progress is kept on the device only, per application id. Evidence bytes,
/// tokens and server receipts are never stored.
final class RegistrationProgress {
  const RegistrationProgress(this.type, this.fields, this.countryId);
  final TraderType type;
  final Map<String, String> fields;
  final String? countryId;
  static const keys = {'tradingName', 'registrationNumber', 'activities', 'years', 'shipments',
    'legalName', 'entityType', 'signatoryName', 'signatoryRole'};
  Json toJson() => {'type': type.name, 'countryId': countryId,
    'fields': {for (final e in fields.entries) if (keys.contains(e.key)) e.key: e.value}};
  static RegistrationProgress fromJson(Json json) {
    final fields = Map<String, dynamic>.from(json['fields'] as Map);
    final country = json['countryId'];
    return RegistrationProgress(TraderType.values.byName(json['type'] as String),
      {for (final e in fields.entries) if (keys.contains(e.key) && e.value is String) e.key: e.value as String},
      country is String ? requireUuid(country) : null);
  }
}

