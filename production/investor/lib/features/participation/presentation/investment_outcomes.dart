import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Profit and loss with the same size, tone and wording style, so neither
/// outcome is easier to miss. States no amount and promises no result.
class InvestmentOutcomes extends StatelessWidget {
  const InvestmentOutcomes({super.key, this.investorProfitPct});

  /// Null when the terms of the request on screen are not known.
  final String? investorProfitPct;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatCallout(
          lead: copy.outcomeProfitLead,
          message: copy.outcomeProfit(investorProfitPct),
        ),
        const SizedBox(height: ShehnatSpace.space1),
        ShehnatCallout(lead: copy.outcomeLossLead, message: copy.outcomeLoss),
      ],
    );
  }
}
