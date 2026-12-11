import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/services.dart';
import '../data/services_repository.dart';

class BrokerDocumentsPage extends StatefulWidget{
  const BrokerDocumentsPage({super.key,required this.repository});
  final BrokerServicesRepository repository;
  @override State<BrokerDocumentsPage> createState()=>_BrokerDocumentsPageState();
}
class _BrokerDocumentsPageState extends State<BrokerDocumentsPage>{
  late Future<DocumentIndex> data;String type='';
  @override void initState(){super.initState();data=widget.repository.documents();}
  @override void didUpdateWidget(covariant BrokerDocumentsPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)){type='';data=widget.repository.documents();}
  }
  @override Widget build(BuildContext context)=>FutureBuilder<DocumentIndex>(
    key:ObjectKey(widget.repository),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Documents unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.documents()))));
      final index=s.data!;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Document centre',subtitle:'Private owned document metadata'),
        const ShehnatCallout(message:'Document status is not scan status or approval. Download and preview require separate authorized endpoints.'),
        Wrap(spacing:ShehnatSpace.space1,children:[
          for(final t in ['',...index.documents.map((d)=>d.type).toSet()])ChoiceChip(label:Text(t.isEmpty?'All':t.replaceAll('_',' ')),
            selected:type==t,onSelected:(_)=>setState(()=>type=t)),
        ]),
        for(final d in index.filter(type))Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space2),
          child:ShehnatPanel(title:d.type.replaceAll('_',' '),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(d.status),Text(d.createdAt.toIso8601String()),
          ]))),
        if(index.filter(type).isEmpty)const ShehnatEmptyState(title:'No matching documents'),
        if(index.mayBeTruncated)const Text('Showing latest 100 documents only.'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:()=>setState(()=>data=widget.repository.documents())),
      ]);
    });
}
class BrokerActivitiesPage extends StatefulWidget{
  const BrokerActivitiesPage({super.key,required this.repository,required this.listingId,required this.onOpen});
  final BrokerServicesRepository repository;
  final String listingId;
  final ValueChanged<BrokerActivity> onOpen;
  @override State<BrokerActivitiesPage> createState()=>_BrokerActivitiesPageState();
}
class _BrokerActivitiesPageState extends State<BrokerActivitiesPage>{
  late Future<List<BrokerActivity>> data;
  @override void initState(){super.initState();data=widget.repository.activities(widget.listingId);}
  @override void didUpdateWidget(covariant BrokerActivitiesPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)||old.listingId!=widget.listingId)data=widget.repository.activities(widget.listingId);
  }
  @override Widget build(BuildContext context)=>FutureBuilder<List<BrokerActivity>>(
    key:ValueKey((widget.repository,widget.listingId)),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Activities unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.activities(widget.listingId)))));
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Listing activities'),
        const ShehnatCallout(message:'Derived from current server records. This is not a notification inbox or authorization to execute. Refresh before acting.'),
        for(final a in s.data!)Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space2),child:ShehnatPanel(
          title:a.label,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(a.due!=null)Text('Deadline (UTC): ${a.due!.toIso8601String()}'),
            ShehnatButton(label:'Open activity',onPressed:()=>widget.onOpen(a)),
          ]))),
        if(s.data!.isEmpty)const ShehnatEmptyState(title:'No derived activities'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:()=>setState(()=>data=widget.repository.activities(widget.listingId))),
      ]);
    });
}
class BrokerReportPage extends StatefulWidget{
  const BrokerReportPage({super.key,required this.repository,required this.listingId});
  final BrokerServicesRepository repository;final String listingId;
  @override State<BrokerReportPage> createState()=>_BrokerReportPageState();
}
class _BrokerReportPageState extends State<BrokerReportPage>{
  late Future<ListingReport> data;
  @override void initState(){super.initState();data=widget.repository.report(widget.listingId);}
  @override void didUpdateWidget(covariant BrokerReportPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)||old.listingId!=widget.listingId)data=widget.repository.report(widget.listingId);
  }
  @override Widget build(BuildContext context)=>FutureBuilder<ListingReport>(
    key:ValueKey((widget.repository,widget.listingId)),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Report unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.report(widget.listingId)))));
      final r=s.data!;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        ShehnatDocHeader(title:'Listing report',subtitle:'${r.reference} · ${r.status} · ${r.shipmentCount} shipments'),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Cash performance',child:Column(children:[
          for(final e in {'Planned cost':r.plannedCost,'Planned revenue':r.plannedRevenue,'Planned gross':r.plannedGross,
            'Confirmed receipts':r.receipts,'Paid expenses':r.paidCosts,'Observed gross cash':r.observedGross}.entries)
            ShehnatMoneyRow(label:e.key,amount:serviceMoney(e.value),currency:'USD',asOf:'Latest refresh',source:'Approved plan and server records'),
        ])),
        const ShehnatCallout(message:'Non-atomic cash comparison, not settled profit. Exposure utilization and available limits require an authoritative server read model.'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:()=>setState(()=>data=widget.repository.report(widget.listingId))),
      ]);
    });
}
/// Static help only; no fabricated support ticket or contact destination.
class BrokerHelpPage extends StatelessWidget{
  const BrokerHelpPage({super.key});
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
    const ShehnatDocHeader(title:'Help and support'),
    const ShehnatPanel(title:'Unconfirmed financial actions',child:Text('Refresh and reconcile the original request before starting another payment.')),
    const SizedBox(height:ShehnatSpace.space2),
    const ShehnatPanel(title:'Privacy',child:Text('Do not share passwords, access tokens, identity documents or full bank account details in support messages.')),
    const SizedBox(height:ShehnatSpace.space2),
    const ShehnatCallout(message:'Support ticket submission, notification inbox and push/email preferences are not connected.'),
  ]);
}
