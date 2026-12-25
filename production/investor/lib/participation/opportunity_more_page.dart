import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/card_quantities.dart'
    show shownQuantity;
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'journey_page.dart';

/// The whole shipment's figures and goods, one tap from Opportunity details.
class OpportunityMorePage extends StatelessWidget {
  const OpportunityMorePage({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    ShehnatDisplayValue money(String label, String cents) =>
        ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
    return JourneyPage(
      id: 'SHP-04',
      title: copy.moreDetails,
      pullToRefresh: true,
      refresh: () {
        final scope = context.read<FinancialScope>();
        scope.listing(listingId).add(const ReadRequested());
        scope.fundingAllocation(listingId).add(const ReadRequested());
        scope.quantities(listingId).add(const ReadRequested());
      },
      child: InvestorReadView(
        bloc: scope.listing(listingId),
        builder: (d) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatSectionHeader(title: copy.wholeShipment),
            ShehnatMetricGroup(
              inline: true,
              items: [
                money(
                  InvestorStrings().infoExpectedProceeds,
                  d.listing.expectedSaleCents,
                ),
                money(
                  InvestorStrings().infoExpectedMargin,
                  (BigInt.parse(d.listing.expectedSaleCents) -
                          BigInt.parse(d.listing.fundingTargetCents))
                      .toString(),
                ),
              ],
            ),
            InvestorReadView(
              bloc: scope.fundingAllocation(listingId),
              builder: (allocation) => allocation.depositWaived
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        const Divider(height: 1),
                        ShehnatMetricGroup(
                          inline: true,
                          items: [
                            money(
                              copy.brokerDepositShare(
                                shownQuantity(d.listing.managerCapitalPct),
                              ),
                              allocation.progress.managerDepositCents,
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            sectionGap,
            ShehnatSectionHeader(title: copy.goods),
            InvestorReadView(
              bloc: scope.quantities(listingId),
              builder: QuantityLines.new,
            ),
          ],
        ),
      ),
    );
  }
}
