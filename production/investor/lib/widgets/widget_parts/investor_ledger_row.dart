part of '../investor_financial.dart';

/// Monetary presentation boundary: cents are formatted once without doubles.
/// Date metadata is explicit; never substitute the device date for a server fact.
class InvestorLedgerRow extends StatelessWidget {
  const InvestorLedgerRow({super.key,required this.label,required this.cents,
    required this.currency,this.source,this.asOf,this.timestampLabel});
  final String label,cents,currency;
  final String? source,asOf,timestampLabel;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    return ShehnatMoneyRow(label:label,amount:usdAmountFromCents(cents),currency:currency,
      asOf:asOf==null?null:'${timestampLabel??copy.asOf}: $asOf',source:source);
  }
}
