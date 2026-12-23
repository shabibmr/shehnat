import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';

class ShipmentMilestoneTimeline extends StatelessWidget {
  const ShipmentMilestoneTimeline({
    super.key,
    required this.shipment,
    required this.labelForStage,
    required this.emptyLabel,
  });

  final ShipmentProgress shipment;
  final String Function(int stage) labelForStage;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    // Only the last matching event is current. With no matching event, the
    // server's current stage is stated on its own, without a date or marker.
    final current = shipment.milestones.lastIndexWhere(
      (event) => event.stage == shipment.stage,
    );
    final currentStatus = current < 0
        ? Text(
            InvestorStrings.of(context)
                .currentShipmentStatus(labelForStage(shipment.stage)),
          )
        : null;
    if (shipment.milestones.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [currentStatus!, Text(emptyLabel)],
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?currentStatus,
        for (var index = 0; index < shipment.milestones.length; index++)
          _MilestoneTile(
            label: labelForStage(shipment.milestones[index].stage),
            recordedAt: shipment.milestones[index].recordedAt,
            isCurrent: index == current,
            isLast: index == shipment.milestones.length - 1,
            colorScheme: colors,
            textTheme: theme.textTheme,
          ),
      ],
    );
  }
}

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile({
    required this.label,
    required this.recordedAt,
    required this.isCurrent,
    required this.isLast,
    required this.colorScheme,
    required this.textTheme,
  });

  final String label;
  final String recordedAt;
  final bool isCurrent;
  final bool isLast;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    // Keep the full recorded instant, including its localized time. Invalid
    // server text remains visible rather than being replaced with a guess.
    final dateLabel = formatInstantText(context, recordedAt);
    final markerColor = isCurrent ? colorScheme.primary : colorScheme.outline;
    final spoken = '$label, $dateLabel';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: isCurrent
          ? InvestorStrings.of(context).currentStageLabel(spoken)
          : spoken,
      // The connector fills the row, so it still reaches the next marker when
      // the text wraps or is scaled up.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 24,
              child: Column(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCurrent ? markerColor : colorScheme.surface,
                      border: Border.all(color: markerColor, width: 2),
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        key: const ValueKey('milestone-connector'),
                        width: 2,
                        color: colorScheme.outlineVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  '$label\n$dateLabel',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                    color: isCurrent
                        ? colorScheme.primary
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
