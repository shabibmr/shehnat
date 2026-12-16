import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/participation/data.dart' show participationError;
import 'package:shehnat_investor/l10n/investor_strings.dart';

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
    // Use readable foreground for all statuses; icons and explicit words
    // communicate tone without relying on low-contrast status colors.
    final t = ShehnatTokens.of(context);
    final (color,icon) = switch (tone) {
      StatusTone.neutral => (t.inkMuted,Icons.info_outline),
      StatusTone.success => (t.statusPositive,Icons.check_circle_outline),
      StatusTone.warning => (t.statusAttention,Icons.warning_amber_outlined),
      StatusTone.danger => (t.statusNegative,Icons.error_outline),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        liveRegion: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start,children:[
          ExcludeSemantics(child:Icon(icon,color:color,size:20)),
          const SizedBox(width:ShehnatSpace.space1),
          Expanded(child:Text(label,style:Theme.of(context).textTheme.bodyLarge?.copyWith(color:t.ink))),
        ]),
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
    final shown = _shown(cents, InvestorStrings.of(context).amountUnavailable);
    return Text(shown,textDirection:TextDirection.ltr,style:(style ?? Theme.of(context).textTheme.bodyLarge)?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]));
  }
}

String _shown(String cents, String unavailable) {
  try {
    return usdFromCents(cents);
  } on FormatException {
    return unavailable;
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
      child: LayoutBuilder(builder: (context, constraints) {
        final amount = MoneyText(cents: cents, style: Theme.of(context).textTheme.titleMedium);
        if (constraints.maxWidth < 340 || MediaQuery.textScalerOf(context).scale(16) > 22) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(label), const SizedBox(height: 8), amount]);
        }
        return Row(children: [Expanded(child: Text(label)), const SizedBox(width: 12),
          Flexible(child: amount)]);
      }),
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

class TransactionRow extends StatelessWidget {
  const TransactionRow({super.key, required this.transaction});

  final WalletTransaction transaction;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: LayoutBuilder(builder: (context, constraints) {
        final caption = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(transaction.kind),
          Text(transaction.postedAt, style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: ShehnatTokens.of(context).inkMuted)),
        ]);
        final amount = MoneyText(cents: transaction.amountCents);
        if (constraints.maxWidth < 340 || MediaQuery.textScalerOf(context).scale(16) > 22) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [caption, const SizedBox(height: 8), amount]);
        }
        return Row(children: [Expanded(child: caption), const SizedBox(width: 12),
          Flexible(child: amount)]);
      }),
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
      final loading = InvestorStrings.of(context).loading;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(semanticsLabel: loading),
              const SizedBox(height: 12),
              Text(loading),
            ],
          ),
        ),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(liveRegion:true, child:ShehnatCallout(message:errorText(error!),tone:ShehnatCalloutTone.error)),
      );
    }
    if (empty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ShehnatEmptyState(title:emptyMessage),
      );
    }
    return child;
  }
}

String errorText(Object error) {
  return participationError(error);
}
