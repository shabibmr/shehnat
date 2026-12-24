part of '../investor_financial.dart';

class InvestorLedgerKpi extends StatelessWidget {
  const InvestorLedgerKpi({super.key,required this.label,required this.cents,
    required this.currency,this.source,this.asOf,this.timestampLabel,this.signature=false,this.illustration});
  final String label,cents,currency;
  final String? source,asOf,timestampLabel;
  final bool signature;
  final ShehnatArt? illustration;
  @override
  Widget build(BuildContext context){
    return ShehnatKpiCard(label:label,value:usdAmountFromCents(cents),currency:currency,
      asOf:asOf,source:source,
      signature:signature,illustration:illustration);
  }
}
