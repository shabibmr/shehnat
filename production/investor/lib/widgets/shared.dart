import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

enum StatusTone { neutral, success, warning, danger }

/// Status is the words in [label]. Colour only reinforces that word.
class StatusLine extends StatelessWidget {
  const StatusLine({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      StatusTone.neutral => ShehnatColors.muted,
      StatusTone.success => ShehnatColors.success,
      StatusTone.warning => ShehnatColors.warning,
      StatusTone.danger => ShehnatColors.danger,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: color),
      ),
    );
  }
}

class MoneyText extends StatelessWidget {
  const MoneyText({super.key, required this.cents, this.style});

  final String cents;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final shown = _shown(cents);
    return Text(shown, style: style ?? Theme.of(context).textTheme.bodyLarge);
  }
}

String _shown(String cents) {
  try {
    return usdFromCents(cents);
  } on FormatException {
    return cents;
  }
}

class FigureRow extends StatelessWidget {
  const FigureRow({super.key, required this.label, required this.cents});

  final String label;
  final String cents;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          MoneyText(
            cents: cents,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}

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
              Text('Stage ${listing.stage}'),
              if (listing.shareholder.isShareholderListing) const Text('Shareholder Listing'),
              if (listing.shareholder.depositWaived) const Text('Deposit waived'),
              FigureRow(
                label: 'Funding target',
                cents: listing.fundingTargetCents,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TransactionRow extends StatelessWidget {
  const TransactionRow({super.key, required this.transaction});

  final WalletTransaction transaction;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(transaction.kind),
                Text(
                  transaction.postedAt,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: ShehnatColors.muted),
                ),
              ],
            ),
          ),
          MoneyText(cents: transaction.amountCents),
        ],
      ),
    );
  }
}

/// One body for a screen that is loading, failed, empty, or ready.
class AsyncBody extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.loading,
    this.error,
    required this.empty,
    required this.emptyMessage,
    required this.child,
  });

  final bool loading;
  final Object? error;
  final bool empty;
  final String emptyMessage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(),
            SizedBox(height: 12),
            Text('Loading'),
          ],
        ),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(errorText(error!)),
      );
    }
    if (empty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(emptyMessage),
      );
    }
    return child;
  }
}

String errorText(Object error) {
  if (error is ApiException) return error.code;
  return 'The request failed';
}
