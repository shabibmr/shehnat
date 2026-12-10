import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

class RegistrationStates {
  const RegistrationStates(this.party, this.applications);
  final Party party;
  final List<KycApplication> applications;
}

final registrationStatesProvider = FutureProvider.autoDispose<RegistrationStates>((ref) async {
  final api = ref.watch(investorApiProvider);
  final data = await Future.wait([api.party(), api.applications()]);
  return RegistrationStates(
    Party.fromJson(data[0]),
    KycApplication.listFromJson(data[1])
        .where((a) => a.applicationType == 'identity_kyc')
        .toList(growable: false),
  );
});

String registrationStatusLabel(String status) => switch (status) {
  'not_submitted' => 'Not submitted',
  'draft' => 'Draft',
  'submitted' => 'Submitted',
  'pending' || 'under_review' => 'Under review',
  'returned' => 'Returned for correction',
  'rejected' => 'Rejected',
  'approved' => 'Approved',
  'withdrawn' => 'Withdrawn',
  'expired' => 'Expired',
  _ => 'Status unavailable',
};

String registrationActionMessage(KycApplication application) => switch (application.status) {
  'draft' => 'Complete the identity application before submitting.',
  'returned' => 'Correct the requested details and evidence before resubmission.',
  'rejected' => 'Resubmission is unavailable. Contact support for exceptional owner reopening.',
  'submitted' || 'under_review' => 'Await the review decision.',
  'approved' => 'Identity verification completed.',
  _ => 'No submission action is available.',
};
