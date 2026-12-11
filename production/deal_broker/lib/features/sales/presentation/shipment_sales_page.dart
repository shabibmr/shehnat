import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/sales.dart';
import '../data/sales_repository.dart';

typedef InvoicePicker=Future<InvoiceDraft?> Function(SaleSnapshot snapshot);
typedef ReceiptPicker=Future<ReceiptDraft?> Function(SaleSnapshot snapshot);

class ShipmentSalesPage extends StatefulWidget{
  const ShipmentSalesPage({super.key,required this.repository,required this.shipmentId,
    required this.listingId,this.pickInvoice,this.pickReceipt});
  final SalesRepository repository;
  final String shipmentId,listingId;
  final InvoicePicker? pickInvoice;
  final ReceiptPicker? pickReceipt;
  @override State<ShipmentSalesPage> createState()=>_ShipmentSalesPageState();
}
class _ShipmentSalesPageState extends State<ShipmentSalesPage>{
  late Future<(SaleSnapshot,SalesJson,SalesJson,ProceedsSummary,SalesIntent?)> data;
  bool busy=false,uncertain=false;
  int generation=0;
  Future<(SaleSnapshot,SalesJson,SalesJson,ProceedsSummary,SalesIntent?)> load()async{
    final repo=widget.repository,shipment=widget.shipmentId,listing=widget.listingId;
    final s=await repo.load(shipment),id=s.sale?.id;
    return (s,id==null?{'items':[],'hasMore':false}:await repo.receipts(id),
      id==null?{'items':[],'hasMore':false}:await repo.shortfalls(id),
      await repo.proceeds(listing),await repo.pending(shipment));
  }
  @override void initState(){super.initState();data=load();}
  @override void didUpdateWidget(covariant ShipmentSalesPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)||old.shipmentId!=widget.shipmentId||old.listingId!=widget.listingId){
      generation++;busy=false;uncertain=false;data=load();
    }
  }
  Future<void> command(SaleSnapshot s,{required bool invoice,SalesIntent? pending})async{
    if(busy||(uncertain&&pending==null))return;
    final g=generation,repo=widget.repository,shipment=widget.shipmentId;
    setState(()=>busy=true);
    try{
      final invoiceDraft=pending==null&&invoice?await widget.pickInvoice?.call(s):null;
      final receiptDraft=pending==null&&!invoice?await widget.pickReceipt?.call(s):null;
      if(pending==null&&invoiceDraft==null&&receiptDraft==null)return;
      if(!mounted||g!=generation)return;
      final amount=pending?.body['amountCents']??invoiceDraft?.amountCents??receiptDraft?.amountCents;
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:Text(pending!=null?'Retry original receipt':invoice?'Submit invoice':'Submit payment observation'),
        content:Text('USD ${salesMoney(salesCents(amount))}. Independent review is required; this is not confirmation of collected funds.'),
        actions:[ShehnatButton(label:'Cancel',variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
          ShehnatButton(label:'Confirm',onPressed:()=>Navigator.pop(c,true))]));
      if(ok!=true||!mounted||g!=generation)return;
      if(pending!=null){await repo.retry(shipment);}else if(invoiceDraft!=null){await repo.submitInvoice(s,invoiceDraft);}
      else{await repo.submitReceipt(s,receiptDraft!);}
      if(mounted&&g==generation)setState((){uncertain=false;data=load();});
    }catch(_){if(mounted&&g==generation)setState((){uncertain=true;data=load();});}
    finally{if(mounted&&g==generation)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>FutureBuilder<(SaleSnapshot,SalesJson,SalesJson,ProceedsSummary,SalesIntent?)>(
    key:ValueKey((widget.repository,widget.shipmentId,widget.listingId)),future:data,builder:(c,result){
      if(result.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(result.hasError||!result.hasData)return Center(child:ShehnatEmptyState(title:'Sales unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=load()))));
      final (s,receipts,shortfalls,proceeds,pending)=result.data!,sale=s.sale;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Sales and collections',subtitle:'Invoices and independently verified receipts'),
        const SizedBox(height:ShehnatSpace.space2),
        if(uncertain||pending!=null)const ShehnatCallout(message:'Previous submission needs reconciliation. Refresh before taking further action; reuse the original receipt command.'),
        if(pending!=null)ShehnatButton(label:'Retry original receipt',loading:busy,onPressed:busy?null:()=>command(s,invoice:false,pending:pending)),
        if(sale==null||sale.canCorrect)ShehnatButton(label:sale==null?'Record invoice':'Correct returned invoice',
          onPressed:!busy&&!uncertain&&pending==null&&widget.pickInvoice!=null?()=>command(s,invoice:true):null),
        if(sale!=null)ShehnatPanel(title:'Invoice and collection',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${sale.reference??'Invoice'} · ${sale.status}'),
          Text('Collection: ${sale.collectionStatus.replaceAll('_',' ')}'),
          if(sale.reason!=null)Text(sale.reason!),
          for(final e in {'Expected sales':sale.expected,'Invoice amount':sale.invoice,'Confirmed receipts':sale.received,
            'Approved shortfall':sale.shortfall,'Outstanding':sale.outstanding}.entries)
            ShehnatMoneyRow(label:e.key,amount:salesMoney(e.value),currency:'USD',asOf:'Latest refresh',source:'Server sale summary'),
          if(sale.canSubmitReceipt)ShehnatButton(label:'Record buyer payment',
            onPressed:!busy&&!uncertain&&pending==null&&widget.pickReceipt!=null?()=>command(s,invoice:false):null),
          if(!s.executionEnabled)const ShehnatCallout(message:'Financial posting is disabled. Receipt observations are not posted collections.'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Receipt verification',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final raw in (receipts['items'] as List))...[
            Text('${raw['status']} · USD ${salesMoney(salesCents(raw['amount_cents']))}'),
            if(raw['decision_reason']!=null)Text(raw['decision_reason'] as String),
            if(raw['status']=='reconciliation_required')const ShehnatCallout(message:'Payment exception requires Treasury reconciliation.'),
            const SizedBox(height:ShehnatSpace.space1),
          ],
          if(receipts['hasMore']==true)const Text('Showing latest 100 receipt records.'),
          if((receipts['items'] as List).isEmpty)const Text('No visible receipts'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Payment shortfalls',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final raw in (shortfalls['items'] as List))
            Text('${raw['status']} · USD ${salesMoney(salesCents(raw['amount_cents']))}'),
          if(shortfalls['hasMore']==true)const Text('Showing latest 100 visible shortfalls.'),
          const ShehnatCallout(message:'Shortfall decisions remain with authorized staff.'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Listing-level proceeds',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final e in {'Received':proceeds.received,'Reserved':proceeds.reserved,'Consumed':proceeds.consumed,'Available':proceeds.available}.entries)
            ShehnatMoneyRow(label:e.key,amount:salesMoney(e.value),currency:'USD',asOf:'Latest refresh',source:'Server proceeds summary'),
          Text('Reconciliation: ${proceeds.reconciliation}'),
          for(final r in proceeds.items)Text('${r['status']} · USD ${salesMoney(salesCents(r['amount_cents']))}'),
          if(proceeds.hasMore)const Text('Showing latest 100 utilization requests.'),
          const ShehnatCallout(message:'Proceeds allocation requires independent authorization. Available proceeds are not withdrawable wallet funds.'),
        ])),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:busy?null:()=>setState(()=>data=load())),
      ]);
    });
}
