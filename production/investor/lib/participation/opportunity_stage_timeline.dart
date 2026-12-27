import 'package:shehnat_investor/widgets/gold_border.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

enum StageStepState { completed, current, upcoming }

enum StageDateKind { recorded, estimated, pending }

@immutable
class OpportunityStageItem {
  const OpportunityStageItem({
    required this.stage,
    required this.state,
    required this.dateKind,
    this.instantText,
    this.calendarDate,
  });

  final int stage;
  final StageStepState state;
  final StageDateKind dateKind;
  final String? instantText;
  final DateTime? calendarDate;
}

/// Resolves the overall 0–6 stage timeline for an opportunity using strict
/// priority: recorded milestone > broker-specified estimate > derived estimate
/// from anchor date + cycleDays > pending (never fabricating dates).
List<OpportunityStageItem> resolveOpportunityStages(
  ListingDetail detail,
  ListingProgress? progress,
) {
  final currentStage = progress?.stage ?? detail.listing.stage;
  final recordedByStage = <int, String>{};
  final recordedInstantByStage = <int, DateTime?>{};

  if (progress != null) {
    for (final shipment in progress.shipments) {
      for (final milestone in shipment.milestones) {
        final existing = recordedByStage[milestone.stage];
        if (existing == null) {
          recordedByStage[milestone.stage] = milestone.recordedAt;
          recordedInstantByStage[milestone.stage] =
              DateTime.tryParse(milestone.recordedAt);
          continue;
        }
        final existingInstant = recordedInstantByStage[milestone.stage];
        final nextInstant = DateTime.tryParse(milestone.recordedAt);
        if (nextInstant != null &&
            (existingInstant == null || nextInstant.isAfter(existingInstant))) {
          recordedByStage[milestone.stage] = milestone.recordedAt;
          recordedInstantByStage[milestone.stage] = nextInstant;
        }
      }
    }
  }

  final fundedAtText = progress?.schedule?.fundedAt;
  final fundedAt = fundedAtText == null ? null : DateTime.tryParse(fundedAtText);
  final anchorDate = fundedAt != null
      ? DateTime.utc(fundedAt.toUtc().year, fundedAt.toUtc().month, fundedAt.toUtc().day)
      : detail.listing.tradeStart;

  final cycleDays = progress?.effectiveCycleDays ??
      progress?.schedule?.effectiveCycleDays ??
      detail.listing.cycleDays;

  return [
    for (var stage = 0; stage <= 6; stage++)
      () {
        final state = stage < currentStage
            ? StageStepState.completed
            : stage == currentStage
                ? StageStepState.current
                : StageStepState.upcoming;
        final recorded = recordedByStage[stage];
        if (recorded != null) {
          return OpportunityStageItem(
            stage: stage,
            state: state,
            dateKind: StageDateKind.recorded,
            instantText: recorded,
          );
        }
        final brokerEstimate = detail.listing.estimatedStageDates[stage];
        if (brokerEstimate != null) {
          return OpportunityStageItem(
            stage: stage,
            state: state,
            dateKind: StageDateKind.estimated,
            calendarDate: brokerEstimate,
          );
        }
        if (anchorDate != null && stage == 0) {
          return OpportunityStageItem(
            stage: stage,
            state: state,
            dateKind: StageDateKind.estimated,
            calendarDate: anchorDate,
          );
        }
        if (anchorDate != null && stage > 0 && cycleDays > 0) {
          final offset = (cycleDays * stage / 6).round();
          return OpportunityStageItem(
            stage: stage,
            state: state,
            dateKind: StageDateKind.estimated,
            calendarDate: anchorDate.add(Duration(days: offset)),
          );
        }
        return OpportunityStageItem(
          stage: stage,
          state: state,
          dateKind: StageDateKind.pending,
        );
      }(),
  ];
}

class OpportunityStageTimeline extends StatelessWidget {
  const OpportunityStageTimeline({
    super.key,
    required this.detail,
    this.progress,
  });

  final ListingDetail detail;
  final ListingProgress? progress;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final items = resolveOpportunityStages(detail, progress);

    return Material(
      key: const Key('opportunity-stages'),
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: GoldBorders.of(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                copy.shipmentStagesTitle,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < items.length; i++)
              _OpportunityStageRow(
                item: items[i],
                isLast: i == items.length - 1,
                copy: copy,
                tokens: t,
                textTheme: text,
              ),
          ],
        ),
      ),
    );
  }
}

class _OpportunityStageRow extends StatelessWidget {
  const _OpportunityStageRow({
    required this.item,
    required this.isLast,
    required this.copy,
    required this.tokens,
    required this.textTheme,
  });

  final OpportunityStageItem item;
  final bool isLast;
  final InvestorStrings copy;
  final ShehnatTokens tokens;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final label = copy.homeStage(item.stage);
    final dateText = switch (item.dateKind) {
      StageDateKind.recorded => formatInstantText(context, item.instantText!),
      StageDateKind.estimated => copy.estimatedStageDate(
          formatDateText(item.calendarDate!.toIso8601String()),
        ),
      StageDateKind.pending => copy.stageDatePending,
    };

    final isCompleted = item.state == StageStepState.completed;
    final isCurrent = item.state == StageStepState.current;
    final isUpcoming = item.state == StageStepState.upcoming;

    final markerColor = isCurrent
        ? ShehnatColors.gold
        : isCompleted
            ? tokens.statusPositive
            : tokens.line;
    final fillColor = isCompleted || isCurrent ? markerColor : tokens.surface;
    final labelColor = isUpcoming ? tokens.inkMuted : tokens.ink;
    final dateColor =
        isUpcoming || item.dateKind != StageDateKind.recorded
            ? tokens.inkMuted
            : tokens.ink;

    final spoken = '$label, $dateText';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: isCurrent ? copy.currentStageLabel(spoken) : spoken,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 24,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Container(
                      width: isCurrent ? 14 : 12,
                      height: isCurrent ? 14 : 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: fillColor,
                        border: Border.all(
                          color: markerColor,
                          width: isCurrent ? 2.5 : 2,
                        ),
                      ),
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: isCompleted
                            ? tokens.statusPositive.withValues(alpha: 0.4)
                            : tokens.line,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      label,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight:
                            isCurrent ? FontWeight.w700 : FontWeight.w500,
                        color: labelColor,
                      ),
                    ),
                    Text(
                      dateText,
                      style: textTheme.bodySmall?.copyWith(
                        color: dateColor,
                        fontStyle: item.dateKind == StageDateKind.recorded
                            ? FontStyle.normal
                            : FontStyle.italic,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
