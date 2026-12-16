import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';

/// Monetary presentation boundary: cents are formatted once without doubles.
/// Date metadata is explicit; never substitute the device date for a server fact.
class InvestorLedgerRow extends StatelessWidget {
  const InvestorLedgerRow({super.key,required this.label,required this.cents,
    required this.currency,required this.source,this.asOf,this.timestampLabel='As of'});
  final String label,cents,currency,source,timestampLabel;
  final String? asOf;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    return ShehnatMoneyRow(label:label,amount:usdAmountFromCents(cents),currency:currency,
      asOf:asOf==null?copy.timestampUnavailable:'$timestampLabel: $asOf',source:source);
  }
}

class InvestorLedgerKpi extends StatelessWidget {
  const InvestorLedgerKpi({super.key,required this.label,required this.cents,
    required this.currency,required this.source,this.asOf,this.timestampLabel='As of',this.signature=false});
  final String label,cents,currency,source,timestampLabel;
  final String? asOf;
  final bool signature;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    return ShehnatKpiCard(label:label,value:usdAmountFromCents(cents),currency:currency,
      asOf:asOf??copy.timestampUnavailable,source:asOf==null||timestampLabel==InvestorStrings.of(context).asOf?source:'$source · $timestampLabel: $asOf',
      signature:signature);
  }
}
