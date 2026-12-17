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

String registrationActionMessage(KycApplication application) => switch (application.status) {
  'draft' => const InvestorStrings().completeTheIdentityApplicationBefore,
  'returned' => const InvestorStrings().correctTheRequestedDetailsAnd,
  'rejected' => const InvestorStrings().resubmissionIsUnavailableContactSupport,
  'submitted' || 'under_review' => const InvestorStrings().awaitTheReviewDecision,
  'approved' => const InvestorStrings().identityVerificationCompleted,
  _ => const InvestorStrings().noSubmissionActionIsAvailable,
};
