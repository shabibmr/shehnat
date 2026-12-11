import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/completion.dart';
import '../data/settlement_repository.dart';

class ListingCompletionPage extends StatefulWidget{
  const ListingCompletionPage({super.key,required this.repository,required this.listingId});
  final SettlementRepository repository;
  final String listingId;
  @override State<ListingCompletionPage> createState()=>_ListingCompletionPageState();
}
class _ListingCompletionPageState extends State<ListingCompletionPage>{
  late Future<CompletionSummary> data;
  @override void initState(){super.initState();data=widget.repository.load(widget.listingId);}
  @override void didUpdateWidget(covariant ListingCompletionPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)||old.listingId!=widget.listingId)data=widget.repository.load(widget.listingId);
  }
  void refresh()=>setState(()=>data=widget.repository.load(widget.listingId));
  @override Widget build(BuildContext context)=>FutureBuilder<CompletionSummary>(
    key:ValueKey((widget.repository,widget.listingId)),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Completion data unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:refresh)));
      final v=s.data!,asOf=v.observedAt.toIso8601String();
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        ShehnatDocHeader(title:'Listing completion',subtitle:'${v.reference} · ${v.status}'),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Expected versus observed gross result',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final e in {'Expected sales':v.expectedSales,'Approved planned cost':v.plannedCost,
            'Expected gross result':v.plannedGross,'Confirmed sale receipts':v.confirmedSales,
            'Posted expense payments':v.paidCosts,'Observed gross cash result':v.observedGross,'Gross variance':v.grossVariance}.entries)
            ShehnatMoneyRow(label:e.key,amount:settlementMoney(e.value),currency:'USD',asOf:asOf,source:'Approved plan / server cash summaries'),
          const ShehnatCallout(message:'Observed receipts less paid expenses is a cash diagnostic, not final net profit. Unpaid obligations, fees, losses and allocation rules are not resolved here. Data is read across endpoints, not an atomic settlement snapshot.'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Completion diagnostics',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final d in v.diagnostics)Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space1),child:Text(d)),
          for(final sh in v.shipments)Text('${sh.name}: stage ${sh.stage} · ${sh.collectionStatus.replaceAll('_',' ')}'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        const ShehnatPanel(title:'Settlement statement',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Settlement proposal: unavailable'),
          Text('Manager profit share: unavailable'),
          Text('Capital return and loss allocation: unavailable'),
          Text('Approval and payment: unavailable'),
          ShehnatCallout(message:'A broker-authorized settlement statement API is not implemented. No local estimates or payment claims substitute for approved statements.'),
        ])),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:refresh),
      ]);
    });
}

class SettlementHistoryPage extends StatefulWidget{
  const SettlementHistoryPage({super.key,required this.repository,required this.onOpen});
  final SettlementRepository repository;
  final ValueChanged<String> onOpen;
  @override State<SettlementHistoryPage> createState()=>_SettlementHistoryPageState();
}
class _SettlementHistoryPageState extends State<SettlementHistoryPage>{
  late Future<List<SettlementJson>> data;
  @override void initState(){super.initState();data=widget.repository.listingHistory();}
  @override void didUpdateWidget(covariant SettlementHistoryPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository))data=widget.repository.listingHistory();
  }
  @override Widget build(BuildContext context)=>FutureBuilder<List<SettlementJson>>(
    key:ObjectKey(widget.repository),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Listings unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.listingHistory()))));
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Listing financial history'),
        const ShehnatCallout(message:'Latest owned listings only. Listing status is not settlement status; historical settlement reports require an additional server API.'),
        for(final l in s.data!)Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space2),child:ShehnatPanel(
          title:(l['name']??l['listing_number']) as String,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(l['status'] as String),
            ShehnatButton(label:'View completion summary',variant:ShehnatButtonVariant.secondary,
              onPressed:()=>widget.onOpen(settlementId(l['id']))),
          ]))),
      ]);
    });
}
