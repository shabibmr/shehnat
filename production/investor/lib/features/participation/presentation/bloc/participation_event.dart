import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';

sealed class ParticipationEvent {
  const ParticipationEvent();
}

final class AmountReviewed extends ParticipationEvent {
  const AmountReviewed(this.amountCents,this.review);
  final String amountCents;
  final InvestmentReview review;
}

final class RiskAcknowledged extends ParticipationEvent {
  const RiskAcknowledged(this.accepted);
  final bool accepted;
}

final class AmountEditRequested extends ParticipationEvent {
  const AmountEditRequested();
}

final class ContributionConfirmed extends ParticipationEvent {
  const ContributionConfirmed(this.context);
  final ParticipationContext context;
}
