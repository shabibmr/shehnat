import '../../../core/data/api_client.dart';

/// DBR-014 evidence rules matching POST /api/v1/me/documents and
/// kyc_upload_evidence: PDF/JPEG/PNG, 1 byte to 5 MiB, filename 1-200 chars.
/// The server scans synchronously (ClamAV) and stores encrypted, owner-scoped
/// document versions; only a `clean` version id is ever used.
const maxEvidenceBytes = 5 * 1024 * 1024;
const registrationEvidenceTypes = {'photo_id', 'proof_of_address', 'trading_profile'};

enum EvidenceFailure {
  unsupportedType, tooLarge, empty, invalidName, unsafeDocument, invalidFile,
  scannerUnavailable, storageUnavailable, rateLimited, notVerified, uncertain,
}

extension EvidenceFailureRetry on EvidenceFailure {
  /// Retry is always user-initiated; nothing is retried automatically.
  bool get retryable => const {EvidenceFailure.scannerUnavailable, EvidenceFailure.storageUnavailable,
    EvidenceFailure.rateLimited, EvidenceFailure.uncertain}.contains(this);
}

final class EvidenceUploadException implements Exception {
  const EvidenceUploadException(this.failure);
  final EvidenceFailure failure;
}

/// Returns the MIME type for a valid file or throws [EvidenceUploadException].
String validateEvidenceFile(String type, String filename, int size) {
  if (!registrationEvidenceTypes.contains(type)) throw ArgumentError('Invalid evidence type');
  final name = filename.trim();
  if (name.isEmpty || filename.length > 200 || filename.contains('/') || filename.contains('\\')) {
    throw const EvidenceUploadException(EvidenceFailure.invalidName);
  }
  if (size <= 0) throw const EvidenceUploadException(EvidenceFailure.empty);
  if (size > maxEvidenceBytes) throw const EvidenceUploadException(EvidenceFailure.tooLarge);
  final lower = name.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  throw const EvidenceUploadException(EvidenceFailure.unsupportedType);
}

EvidenceFailure evidenceFailureFor(Object error) => switch (error) {
      EvidenceUploadException(:final failure) => failure,
      ApiFailure(status: 422, code: 'unsafe_document') => EvidenceFailure.unsafeDocument,
      ApiFailure(status: 400) => EvidenceFailure.invalidFile,
      ApiFailure(status: 413) => EvidenceFailure.tooLarge,
      ApiFailure(status: 429) => EvidenceFailure.rateLimited,
      ApiFailure(status: 503, code: 'scanner_unavailable') => EvidenceFailure.scannerUnavailable,
      ApiFailure(status: 503) => EvidenceFailure.storageUnavailable,
      StateError() => EvidenceFailure.notVerified,
      _ => EvidenceFailure.uncertain,
    };

enum EvidencePhase { uploading, clean, failed }

final class EvidenceUploadStatus {
  const EvidenceUploadStatus.uploading(this.filename) : phase = EvidencePhase.uploading, failure = null, versionId = null;
  const EvidenceUploadStatus.clean(this.filename, String this.versionId) : phase = EvidencePhase.clean, failure = null;
  const EvidenceUploadStatus.failed(this.filename, EvidenceFailure this.failure) : phase = EvidencePhase.failed, versionId = null;
  final EvidencePhase phase;
  final String filename;
  final EvidenceFailure? failure;
  final String? versionId;
}
