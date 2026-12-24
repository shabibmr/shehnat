part of '../kyc_required.dart';

/// Plain words and one next step, in place of a refused screen section.
class KycRequired extends StatelessWidget {
  const KycRequired({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final (title, body, action, path) = switch (_unfinishedKyc(context)) {
      'pending' || 'submitted' || 'under_review' => (
        copy.kycReviewTitle,
        copy.kycReviewBody,
        copy.kycViewStatus,
        '/kyc/status',
      ),
      'returned' => (
        copy.kycUpdateTitle,
        copy.kycUpdateBody,
        copy.kycUpdateAction,
        '/kyc',
      ),
      'rejected' || 'withdrawn' => (
        copy.kycCheckTitle,
        copy.kycCheckBody,
        copy.kycViewStatus,
        '/kyc/status',
      ),
      _ => (copy.kycTitle, copy.kycBody, copy.kycAction, '/kyc'),
    };
    return InvestorKycCard(
      title: title,
      body: body,
      action: action,
      onPressed: () => context.push(path),
    );
  }
}
