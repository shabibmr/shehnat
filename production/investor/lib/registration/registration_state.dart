import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

class RegistrationStates {
  const RegistrationStates(this.party, this.applications);
  final Party party;
  final List<KycApplication> applications;
}

Future<RegistrationStates> loadRegistrationStates(InvestorApi api) async {
  final data = await Future.wait([api.party(), api.applications()]);
  return RegistrationStates(
    Party.fromJson(data[0]),
    KycApplication.listFromJson(data[1])
        .where((a) => a.applicationType == 'identity_kyc')
        .toList(growable: false),
  );
}

String registrationStatusLabel(String status) => switch (status) {
  'not_submitted' => const InvestorStrings().notSubmitted,
  'draft' => const InvestorStrings().draft,
  'submitted' => const InvestorStrings().submitted,
  'pending' || 'under_review' => const InvestorStrings().underReview,
  'returned' => const InvestorStrings().returnedForCorrection,
  'rejected' => const InvestorStrings().rejected,
  'approved' => const InvestorStrings().approved,
  'withdrawn' => const InvestorStrings().withdrawn,
  'expired' => const InvestorStrings().expired,
  _ => const InvestorStrings().statusUnavailable,
};

/// The state shown first: the party's own outcome wins once it is final.
String effectiveVerificationStatus(RegistrationStates states) {
  final party = states.party.kycStatus;
  if (states.applications.isEmpty || party == 'approved' || party == 'expired') {
    return party;
  }
  return states.applications.first.status;
}

String verificationMessage(InvestorStrings copy, String status) =>
    switch (status) {
      'not_submitted' => copy.verificationNotStarted,
      'draft' => copy.completeTheIdentityApplicationBefore,
      'submitted' => copy.applicationReceived,
      'pending' || 'under_review' => copy.applicationBeingReviewed,
      'returned' => copy.correctTheRequestedDetailsAnd,
      'rejected' => copy.resubmissionIsUnavailableContactSupport,
      'approved' => copy.identityVerificationCompleted,
      'withdrawn' => copy.applicationWithdrawnContact,
      'expired' => copy.verificationExpiredContact,
      _ => copy.noSubmissionActionIsAvailable,
    };

/// Null when the investor has nothing to do in the application.
String? verificationActionLabel(InvestorStrings copy, String status) =>
    switch (status) {
      'not_submitted' => copy.startIdentityVerification,
      'draft' => copy.kycContinueApplication,
      'returned' => copy.kycCorrectApplication,
      _ => null,
    };
