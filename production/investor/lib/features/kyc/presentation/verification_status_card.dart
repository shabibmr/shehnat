import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/registration/registration_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One recorded verification state: what it means and the one next action.
/// The server decides the state; this never implies approval.
class VerificationStatusCard extends StatelessWidget {
  const VerificationStatusCard({
    super.key,
    required this.title,
    required this.label,
    required this.status,
    this.restricted = false,
    this.reason,
    this.onOpenApplication,
  });

  final String title;
  final String label;
  final String status;

  /// The account itself is not active, whatever the application says.
  final bool restricted;
  final String? reason;

  /// Offered only for states the investor can act on. Null hides the action.
  final VoidCallback? onOpenApplication;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final action = restricted ? null : verificationActionLabel(copy, status);
    return InvestorCompactPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatusLine(
            label: label,
            tone: restricted ? StatusTone.danger : _tone(status),
          ),
          if (restricted)
            InvestorNotice(
              lead: copy.accountRestricted,
              message: copy.accountRestrictedBody,
              tone: ShehnatCalloutTone.error,
            )
          else ...[
            if (reason case final reason?) ...[
              InvestorNotice(
                message: reason,
                tone: ShehnatCalloutTone.attention,
              ),
              const SizedBox(height: ShehnatSpace.space1),
            ],
            Text(verificationMessage(copy, status)),
          ],
          if (action != null && onOpenApplication != null) ...[
            const SizedBox(height: ShehnatSpace.space2),
            ScreenButton(
              label: action,
              illustration: ShehnatArt.verification,
              onPressed: onOpenApplication,
            ),
          ],
        ],
      ),
    );
  }

  static StatusTone _tone(String status) => switch (status) {
    'approved' => StatusTone.success,
    'returned' || 'expired' => StatusTone.warning,
    'rejected' => StatusTone.danger,
    _ => StatusTone.neutral,
  };
}
