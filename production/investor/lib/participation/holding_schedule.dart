import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'data.dart';

/// The schedule in words that fit where the trade is: what happened once it is
/// over, what is expected while it runs, and what slipped if it was delayed.
class HoldingSchedule extends StatelessWidget {
  const HoldingSchedule({
    super.key,
    required this.status,
    required this.progress,
  });

  /// The holding's status.
  final String status;
  final ListingProgress progress;

  static DateTime? _day(String? text) {
    final instant = text == null ? null : DateTime.tryParse(text)?.toLocal();
    return instant == null
        ? null
        : DateTime.utc(instant.year, instant.month, instant.day);
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final schedule = progress.schedule;
    final original =
        progress.originalCycleDays ?? schedule?.originalCycleDays;
    final effective =
        progress.effectiveCycleDays ?? schedule?.effectiveCycleDays;
    final cancelled = status == 'cancelled' || status == 'withdrawn';
    final done = !cancelled && (status == 'completed' || progress.stage == 6);
    final funded = _day(schedule?.fundedAt);
    final due = _day(schedule?.revisedExpectedAt);
    // When the last stage was recorded, across the consignments.
    DateTime? finished;
    if (done) {
      for (final shipment in progress.shipments) {
        for (final milestone in shipment.milestones) {
          if (milestone.stage != 6) continue;
          final day = _day(milestone.recordedAt);
          if (day != null && (finished == null || day.isAfter(finished))) {
            finished = day;
          }
        }
      }
    }
    final late = !done && !cancelled && (schedule?.late ?? false);
    final today = _day(DateTime.now().toIso8601String())!;
    final overdueDays = late && due != null ? today.difference(due).inDays : 0;
    final changed =
        original != null && effective != null && original != effective;

    Widget line(IconData icon, String label) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: t.inkMuted),
        ),
        Expanded(
          child: Text(
            label,
            style: text.bodySmall?.copyWith(
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
    String date(DateTime day) => formatDateText(
      // The day is already local; format it without shifting it again.
      DateTime(day.year, day.month, day.day).toIso8601String(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space1,
      children: [
        line(
          Icons.info_outline,
          cancelled
              ? copy.scheduleCancelled
              : done
              ? copy.scheduleCompleted
              : copy.scheduleNow(progress.stage, funded: funded != null),
        ),
        if (late)
          ShehnatCallout(
            tone: ShehnatCalloutTone.attention,
            lead: overdueDays > 0 ? copy.scheduleDelayedBy(overdueDays) : null,
            message: copy.theServerReportsThatThe,
          ),
        if (funded != null)
          line(Icons.calendar_today_outlined, copy.scheduleFunded(date(funded))),
        if (done && finished != null) ...[
          line(Icons.flag_outlined, copy.scheduleCompletedOn(date(finished))),
          if (funded != null)
            line(
              Icons.schedule_outlined,
              copy.scheduleCycle(finished.difference(funded).inDays),
            ),
          if (due != null)
            line(
              Icons.event_available_outlined,
              finished.isAfter(due)
                  ? copy.scheduleLateBy(finished.difference(due).inDays)
                  : copy.scheduleOnTime,
            ),
        ] else if (effective != null && !cancelled)
          line(
            Icons.schedule_outlined,
            done
                ? copy.scheduleCycle(effective)
                : copy.scheduleExpectedCycle(effective),
          ),
        if (changed && !cancelled)
          line(
            Icons.event_repeat_outlined,
            copy.scheduleCycleChanged(original, effective),
          ),
        // Where the trade stood before the change.
        if (changed && !cancelled && funded != null)
          line(
            Icons.history,
            copy.scheduleOriginallyDue(
              date(funded.add(Duration(days: original))),
            ),
          ),
        if (!done && !cancelled)
          if (due == null)
            line(
              Icons.flag_outlined,
              schedule == null
                  ? copy.scheduleDatesUnavailable
                  : copy.scheduleDateAfterFunding,
            )
          else
            line(
              Icons.flag_outlined,
              late
                  ? copy.scheduleWasDue(date(due))
                  : changed
                  ? copy.scheduleRevisedCompletion(date(due))
                  : copy.scheduleExpectedCompletion(date(due)),
            ),
        if (!done && !cancelled && !late && due != null && !due.isBefore(today))
          line(
            Icons.hourglass_empty,
            copy.scheduleDaysLeft(due.difference(today).inDays),
          ),
      ],
    );
  }
}
