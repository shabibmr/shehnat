import 'registration.dart';

/// Identity verification and KYC plan (DBR-011, DB-007).
///
/// KYC belongs to the single shared SHEHNAT party, not to the Deal Broker
/// role. An identity approved for any SHEHNAT app is reused as-is: no new
/// identity_kyc application, evidence or party is created. Renewal of expired
/// KYC needs a backend submission contract that does not exist yet
/// (kyc_submit_identity accepts identity_kyc only), so it fails closed.
enum IdentityVerificationStage {
  /// Approved party KYC is reused; continue to trading registration.
  reuseApproved,
  /// No KYC and no application: one identity_kyc draft may be created.
  start,
  continueDraft,
  correctReturned,
  /// Submitted or under independent review; read-only.
  underReview,
  /// Final unless the owner reopens it; no new application.
  rejectedFinal,
  /// Expired KYC; renewal workflow required (blocked client-side).
  renewalRequired,
  /// Party and application states disagree; refresh before acting.
  unavailable,
}

IdentityVerificationStage planIdentityVerification({required Object? kycStatus,
    required RegistrationApplication? application}) {
  if (kycStatus == 'approved') return IdentityVerificationStage.reuseApproved;
  if (kycStatus == 'expired') return IdentityVerificationStage.renewalRequired;
  if (application != null && application.type != 'identity_kyc') {
    return IdentityVerificationStage.unavailable;
  }
  if (application == null || application.status == 'withdrawn') {
    return switch (kycStatus) {
      'not_submitted' => IdentityVerificationStage.start,
      'rejected' => IdentityVerificationStage.rejectedFinal,
      _ => IdentityVerificationStage.unavailable,
    };
  }
  return switch (application.status) {
    'draft' => IdentityVerificationStage.continueDraft,
    'returned' => IdentityVerificationStage.correctReturned,
    'submitted' || 'under_review' => IdentityVerificationStage.underReview,
    'rejected' => IdentityVerificationStage.rejectedFinal,
    _ => IdentityVerificationStage.unavailable,
  };
}

extension IdentityVerificationSnapshot on OnboardingSnapshot {
  IdentityVerificationStage get identityStage => planIdentityVerification(
      kycStatus: identity['kycStatus'], application: application('identity_kyc'));
  /// Only an editable own application may be changed; never an approved one.
  bool get identityEditable => const {IdentityVerificationStage.continueDraft,
      IdentityVerificationStage.correctReturned}.contains(identityStage);
  /// Trading registration builds on the shared, approved identity only.
  bool get brokerRegistrationAllowed => identityStage == IdentityVerificationStage.reuseApproved;
}
