import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';

/// Presentation-only boundary: preserve exact cents, currency and negative sign.
String investorDisplayMoney(String currency, String cents) {
  final amount = usdAmountFromCents(cents);
  return currency == 'USD'
      ? (amount.startsWith('-') ? r'-$' + amount.substring(1) : r'$' + amount)
      : '$currency $amount';
}

class InvestorMoneyText extends StatelessWidget {
  const InvestorMoneyText({super.key, required this.amount, this.style});
  final String amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Text(
      amount,
      textAlign: TextAlign.right,
      textDirection: TextDirection.ltr,
      softWrap: true,
      style: (style ?? Theme.of(context).textTheme.bodyLarge)?.copyWith(
        fontFamily: 'Inter', package: 'shehnat_ui',
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

/// Equal-width, natural-height paired information. At narrow widths or high
/// text scale, use full-width stacked rows; no clipping or font shrinking.
class InvestorPairedGroup extends StatelessWidget {
  const InvestorPairedGroup({super.key, required this.first, required this.second});
  final Widget first, second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stack = !constraints.maxWidth.isFinite ||
          constraints.maxWidth < 460 ||
          MediaQuery.textScalerOf(context).scale(16) > 22;
      return stack
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              first, const SizedBox(height: ShehnatSpace.space1), second,
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: first),
              const SizedBox(width: ShehnatSpace.space1),
              Expanded(child: second),
            ]);
    },
  );
}

class InvestorMoneyFact extends StatelessWidget {
  const InvestorMoneyFact({super.key, required this.label, required this.cents,
    required this.currency});
  final String label, cents, currency;

  @override
  Widget build(BuildContext context) {
    final tokens = ShehnatTokens.of(context);
    return Semantics(container: true, child: Padding(
      padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.ink)),
        const SizedBox(height: 4),
        InvestorMoneyText(amount: investorDisplayMoney(currency, cents)),
      ]),
    ));
  }
}

/// Monetary presentation boundary: cents are formatted once without doubles.
/// Date metadata is explicit; never substitute the device date for a server fact.
class InvestorLedgerRow extends StatelessWidget {
  const InvestorLedgerRow({super.key,required this.label,required this.cents,
    required this.currency,required this.source,this.asOf,this.timestampLabel});
  final String label,cents,currency,source;
  final String? asOf,timestampLabel;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    final tokens = ShehnatTokens.of(context);
    final caption = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.bodyLarge),
      Text('${asOf==null?copy.timestampUnavailable:'${timestampLabel??copy.asOf}: $asOf'} · $source',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.ink)),
    ]);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space2),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: tokens.line))),
      child: InvestorPairedGroup(
        first: caption,
        second: InvestorMoneyText(amount: investorDisplayMoney(currency,cents)),
      ),
    );
  }
}

class InvestorLedgerKpi extends StatelessWidget {
  const InvestorLedgerKpi({super.key,required this.label,required this.cents,
    required this.currency,required this.source,this.asOf,this.timestampLabel,this.signature=false,this.illustration});
  final String label,cents,currency,source;
  final String? asOf,timestampLabel;
  final bool signature;
  final ShehnatArt? illustration;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    final t=ShehnatTokens.of(context);
    final text=Theme.of(context).textTheme;
    return Semantics(container: true, child: Container(
      padding: const EdgeInsets.all(ShehnatSpace.space3),
      decoration: BoxDecoration(
        color: signature ? t.signatureBg : t.surface,
        border: Border.all(color: signature ? t.signatureBg : t.line),
        borderRadius: BorderRadius.circular(signature ? ShehnatRadius.panel : ShehnatRadius.card),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(label, style: text.bodySmall?.copyWith(color: signature ? t.signatureAccent : t.ink))),
          if (illustration != null && MediaQuery.sizeOf(context).width >= 360)
            ShehnatIllustration(illustration!, size: 56, onDark: signature && t.signatureBg.computeLuminance() < .20),
        ]),
        const SizedBox(height: ShehnatSpace.space1),
        InvestorMoneyText(amount: investorDisplayMoney(currency,cents),
          style: text.displaySmall?.copyWith(fontSize: 36, height: 44/36,
            color: signature ? t.signatureInk : t.ink)),
        const SizedBox(height: ShehnatSpace.space1),
        Text('${copy.asOf} ${asOf??copy.timestampUnavailable}',
          style: text.bodySmall?.copyWith(color: signature ? t.signatureMuted : t.ink)),
        Text('Source: ${asOf==null||timestampLabel==null||timestampLabel==copy.asOf?source:'$source · $timestampLabel: $asOf'}',
          style: text.bodySmall?.copyWith(color: signature ? t.signatureMuted : t.ink)),
      ]),
    ));
  }
}
