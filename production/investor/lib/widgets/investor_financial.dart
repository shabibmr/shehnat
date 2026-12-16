import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';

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
    return ShehnatMoneyRow(label:label,amount:usdAmountFromCents(cents),currency:currency,
      asOf:asOf==null?copy.timestampUnavailable:'${timestampLabel??copy.asOf}: $asOf',source:source);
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
    return ShehnatKpiCard(label:label,value:usdAmountFromCents(cents),currency:currency,
      asOf:asOf??copy.timestampUnavailable,source:asOf==null||timestampLabel==null||timestampLabel==copy.asOf?source:'$source · $timestampLabel: $asOf',
      signature:signature,illustration:illustration);
  }
}
