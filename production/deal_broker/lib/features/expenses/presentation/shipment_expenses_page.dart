import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/expenses.dart';
import '../data/expense_repository.dart';

/// Category and evidence selectors must be supplied by authorized server-backed
/// integrations. Current API lacks customer expense categories and expense upload.
typedef ExpenseDraftPicker=Future<ExpenseDraft?> Function();

class ShipmentExpensesPage extends StatefulWidget {
  const ShipmentExpensesPage({super.key,required this.repository,required this.listingId,
    required this.shipmentId,required this.plannedBudget,this.pickDraft});
  final ExpenseRepository repository;
  final String listingId,shipmentId;
  /// Immutable approved goods + step budget supplied by listing detail, not a
  /// sum of the repeated expense-record planned amounts.
  final BigInt plannedBudget;
  final ExpenseDraftPicker? pickDraft;
  @override State<ShipmentExpensesPage> createState()=>_ShipmentExpensesPageState();
}
class _ShipmentExpensesPageState extends State<ShipmentExpensesPage>{
  late Future<(ExpenseSnapshot,OverrunSummary,ExpenseIntent?)> data;
  int generation=0;bool busy=false,uncertain=false;
  Future<(ExpenseSnapshot,OverrunSummary,ExpenseIntent?)> load()async{
    final repo=widget.repository,listing=widget.listingId,shipment=widget.shipmentId;
    return (await repo.load(shipment),await repo.overruns(listing),await repo.pending(shipment));
  }
  @override void initState(){super.initState();data=load();}
  @override void didUpdateWidget(covariant ShipmentExpensesPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)||old.listingId!=widget.listingId||old.shipmentId!=widget.shipmentId){
      generation++;busy=false;uncertain=false;data=load();
    }
  }
  Future<void> propose(ExpenseIntent? pending)async{
    if(busy||(uncertain&&pending==null))return;
    final g=generation,repo=widget.repository,shipment=widget.shipmentId;
    setState(()=>busy=true);
    try{
      final draft=pending?.draft??await widget.pickDraft?.call();
      if(draft==null||!mounted||g!=generation)return;
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:Text(pending==null?'Submit expense proposal?':'Retry original proposal?'),
        content:Text('${draft.description}\nUSD ${expenseMoney(expenseCents(draft.amountCents))}\nNo payment is authorized by this submission.'),
        actions:[
          ShehnatButton(label:'Cancel',variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
          ShehnatButton(label:'Confirm',onPressed:()=>Navigator.pop(c,true)),
        ]));
      if(ok!=true||!mounted||g!=generation)return;
      if(pending==null){await repo.submit(shipment,draft);}else{await repo.retry(shipment);}
      if(mounted&&g==generation)setState((){uncertain=false;data=load();});
    }catch(_){
      if(mounted&&g==generation)setState((){uncertain=true;data=load();});
    }finally{
      if(mounted&&g==generation)setState(()=>busy=false);
    }
  }
  Future<void> showQuote(ExpenseRecord e)async{
    final g=generation;
    try{
      final q=await widget.repository.quote(widget.listingId,e);
      if(!mounted||g!=generation)return;
      await showDialog<void>(context:context,builder:(c)=>AlertDialog(
        title:const Text('Server overrun assessment'),
        content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Budget excess: USD ${expenseMoney(q.excess)}'),
          Text('Proceeds allocation: USD ${expenseMoney(q.proceeds)}'),
          Text('Capital shortfall: USD ${expenseMoney(q.shortfall)}'),
          const ShehnatCallout(message:'Operations and Treasury must authorize any overrun.'),
        ]),actions:[ShehnatButton(label:'Close',onPressed:()=>Navigator.pop(c))]));
    }catch(_){
      if(mounted&&g==generation)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Quote unavailable. Refresh the expense.')));
    }
  }
  @override Widget build(BuildContext context)=>FutureBuilder<(ExpenseSnapshot,OverrunSummary,ExpenseIntent?)>(
    key:ValueKey((widget.repository,widget.listingId,widget.shipmentId)),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Expense data unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=load()))));
      final (expenses,overruns,pending)=s.data!;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Shipment expenses',subtitle:'Proposals, payments and budget tracking'),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Shipment cost summary',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final e in {'Approved planned budget':widget.plannedBudget,'Confirmed paid expenses':expenses.totalPaid,
            'Budget less paid expenses':widget.plannedBudget-expenses.totalPaid}.entries)
            ShehnatMoneyRow(label:e.key,amount:expenseMoney(e.value),currency:'USD',asOf:'Latest refresh',source:'Approved plan / server expense summary'),
          const ShehnatCallout(message:'Budget less paid is not available escrow or uncommitted capital. Pending commitments are excluded.'),
          if(!expenses.executionEnabled)const ShehnatCallout(message:'Expense payment execution is disabled.'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        if(uncertain||pending!=null)const ShehnatCallout(message:'Prior proposal requires reconciliation. Do not create another command.'),
        ShehnatButton(label:pending==null?'New expense proposal':'Retry original proposal',loading:busy,
          onPressed:!busy&&(pending!=null||(!uncertain&&widget.pickDraft!=null))?()=>propose(pending):null),
        if(widget.pickDraft==null&&pending==null)const ShehnatCallout(message:'New proposals require authorized expense category and scanned evidence selection.'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:busy?null:()=>setState(()=>data=load())),
        if(expenses.hasMore)const Text('Showing latest 100 expense records; paid total is server-wide for this shipment.'),
        for(final e in expenses.items)Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space2),
          child:ShehnatPanel(title:e.description,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${e.kind} · ${e.status}'),
            Text('Budget for expense category/step: USD ${expenseMoney(e.planned)}'),
            if(e.actual!=null)Text('Proposed amount: USD ${expenseMoney(e.actual!)}'),
            if(e.paymentConfirmed)Text('Paid: USD ${expenseMoney(e.paid!)}'),
            if(e.status=='proposed')ShehnatButton(label:'View overrun assessment',variant:ShehnatButtonVariant.secondary,
              onPressed:busy?null:()=>showQuote(e)),
          ]))),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Listing-level Treasury funding',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final e in {'Initial capital':overruns.initialCapital,'Overrun capital':overruns.overrunCapital,
            'Net capital':overruns.totalCapital,'Actual escrow':overruns.actualEscrow,'Expected escrow':overruns.expectedEscrow}.entries)
            ShehnatMoneyRow(label:e.key,amount:expenseMoney(e.value),currency:'USD',asOf:'Latest refresh',source:'Server reconciliation'),
          Text('Reconciliation: ${overruns.reconciliation}'),
          for(final r in overruns.items)Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space1),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('${r.status} · USD ${expenseMoney(r.shortfall)} shortfall'),
              Text(r.reason),if(r.decisionReason!=null)Text(r.decisionReason!),
              if(r.contributionRecorded)const Text('Treasury contribution recorded'),
            ])),
          if(overruns.hasMore)const Text('Showing latest 100 overrun requests.'),
        ])),
      ]);
    });
}
