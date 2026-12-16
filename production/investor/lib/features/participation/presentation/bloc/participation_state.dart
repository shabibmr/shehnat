import 'package:shehnat_investor/participation/submission.dart';

sealed class ParticipationState {
  const ParticipationState({
    this.reviewAmount,
    this.review,
    this.accepted = false,
    this.pending,
    this.error,
  });
  final String? reviewAmount;
  final InvestmentReview? review;
  final bool accepted;
  final PendingContribution? pending;
  final String? error;
  bool get busy => this is ParticipationSubmitting;
}

final class ParticipationDraft extends ParticipationState {
  const ParticipationDraft({
    super.reviewAmount,
    super.review,
    super.accepted,
    super.pending,
    super.error,
  });
}

final class ParticipationSubmitting extends ParticipationState {
  const ParticipationSubmitting({
    required super.reviewAmount,
    required super.pending,
  }) : super(accepted: true);
}

final class ParticipationSucceeded extends ParticipationState {
  const ParticipationSucceeded(this.receipt, PendingContribution intent)
    : super(pending: intent);
  final ContributionReceipt receipt;
}
