import 'fit_text.dart';
import 'illustrations.dart';

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/shehnat_button.dart';
part 'widget_parts/shehnat_status_chip.dart';
part 'widget_parts/shehnat_kpi_card.dart';
part 'widget_parts/shehnat_money_row.dart';
part 'widget_parts/shehnat_panel.dart';
part 'widget_parts/shehnat_shipment_card.dart';
part 'widget_parts/shehnat_timeline.dart';
part 'widget_parts/shehnat_stepper.dart';
part 'widget_parts/shehnat_callout.dart';
part 'widget_parts/shehnat_empty_state.dart';
part 'widget_parts/shehnat_text_field.dart';
part 'widget_parts/shehnat_doc_header.dart';
part 'widget_parts/shehnat_data_table.dart';
part 'widget_parts/shehnat_signature_block.dart';
part 'widget_parts/shehnat_logo.dart';
part 'widget_parts/shehnat_heading.dart';
part 'widget_parts/shehnat_funding_progress.dart';
part 'widget_parts/shehnat_quick_action.dart';

const _numbers = [FontFeature.tabularFigures()];

String _displayMoney(String currency, String amount) => currency == 'USD'
    ? (amount.startsWith('-') ? r'-$' + amount.substring(1) : r'$' + amount)
    : '$currency $amount';
TextStyle? _numberStyle(BuildContext c) =>
    Theme.of(c).textTheme.bodyLarge
        ?.copyWith(fontFeatures: _numbers, fontWeight: FontWeight.w600);

enum ShehnatButtonVariant { primary, secondary, ghost, danger, signature }


enum ShehnatStatus {
  draft('Draft'),
  pending('Pending'),
  inReview('In Review'),
  approved('Approved'),
  funded('Funded'),
  inTransit('In Transit'),
  completed('Completed'),
  settled('Settled'),
  failed('Failed'),
  cancelled('Cancelled');

  const ShehnatStatus(this.label);
  final String label;
}


enum ShehnatMoneyKind { line, deduction, net }


enum ShehnatStepState { done, current, upcoming }

@immutable
class ShehnatMilestone {
  const ShehnatMilestone({
    required this.title,
    required this.state,
    this.date,
    this.detail,
  });
  final String title;
  final ShehnatStepState state;
  final String? date, detail;
}


enum ShehnatCalloutTone { info, attention, error, success }


/// One review-and-confirm dialog for every financial command.
///
/// The safe action (cancel) takes initial keyboard focus so Enter never
/// confirms by accident, the title is announced as a heading and the dialog
/// scrolls under large text. Returns true only on explicit confirmation.
Future<bool> showShehnatConfirmation(
  BuildContext context, {
  required String title,
  required String summary,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  ShehnatArt? illustration,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Semantics(header: true, child: Text(title)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (illustration != null) ...[
            Center(child: ShehnatIllustration(illustration, size: 64)),
            const SizedBox(height: ShehnatSpace.space1),
          ],
          Text(summary),
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialog).colorScheme.error,
                  foregroundColor: Theme.of(dialog).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}


