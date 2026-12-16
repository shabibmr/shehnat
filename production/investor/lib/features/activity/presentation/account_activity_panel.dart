import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

class AccountActivityPanel extends StatelessWidget {
  const AccountActivityPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return ShehnatPanel(
      title: copy.recentAccountActivity,
      child: InvestorReadView(
        bloc: context.watch<FinancialScope>().activity,
        builder: (events) => events.isEmpty
            ? ShehnatEmptyState(title: copy.emptyActivity)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(copy.activityScope),
                  for (final event in events)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Semantics(
                        container: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              copy.activityLabel(event.kind),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            if (event.amountCents case final amount?)
                              Text(InvestorStrings.of(context).usd(usdAmountFromCents(amount))),
                            Text(
                              formatUtcInstant(context, event.occurredAt),
                              style: Theme.of(context).textTheme.bodySmall,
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
