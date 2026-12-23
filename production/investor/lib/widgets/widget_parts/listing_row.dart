part of '../shared.dart';

class ListingRow extends StatelessWidget {
  const ListingRow({super.key, required this.listing, this.onTap});

  final ListingSummary listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                listing.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(InvestorStrings.of(context).stage('${listing.stage}')),
              if (listing.shareholder.isShareholderListing) Text(InvestorStrings.of(context).shareholderListing),
              if (listing.shareholder.depositWaived) Text(InvestorStrings.of(context).depositWaived),
              FigureRow(
                label: InvestorStrings.of(context).fundingTarget,
                cents: listing.fundingTargetCents,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
