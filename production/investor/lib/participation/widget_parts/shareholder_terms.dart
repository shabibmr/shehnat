part of '../journey_page.dart';

class ShareholderTerms extends StatelessWidget {
  const ShareholderTerms(this.terms, {super.key});
  final ShareholderDisclosure terms;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(InvestorStrings.of(context).shareholderListing),
      if (terms.depositWaived) ...[
        Text(InvestorStrings.of(context).dealBrokerDepositWaived),
        if (terms.standInCents != null)
          Text(
            InvestorStrings.of(context)
                .treasuryStandInUsd(formatCents(terms.standInCents!)),
          ),
        if (terms.standInBps != null)
          Text(
            InvestorStrings.of(context)
                .standInShareOfFunding(_bpsPercent(terms.standInBps!)),
          ),
      ],
      if (terms.shareholderShareBps != null && terms.reserveShareBps != null)
        Text(
          InvestorStrings.of(context).shareholderReserveSplit(
            _bpsPercent(terms.shareholderShareBps!),
            _bpsPercent(terms.reserveShareBps!),
          ),
        ),
    ],
  );
}
