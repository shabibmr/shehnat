import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/wallet.dart';
import '../data/wallet_repository.dart';

typedef WithdrawalPicker=Future<(VerifiedDestination,String)?> Function(WalletBalance balance);

class BrokerWalletPage extends StatefulWidget{
  const BrokerWalletPage({super.key,required this.repository,this.pickWithdrawal});
  final WalletRepository repository;
  final WithdrawalPicker? pickWithdrawal;
  @override State<BrokerWalletPage> createState()=>_BrokerWalletPageState();
}
class _BrokerWalletPageState extends State<BrokerWalletPage>{
  late Future<(WalletBalance,WithdrawalPage,WithdrawalIntent?)> data;
  int generation=0;bool busy=false,uncertain=false;
  Future<(WalletBalance,WithdrawalPage,WithdrawalIntent?)> load()async{
    final repo=widget.repository;
    return (await repo.balance(),await repo.withdrawals(),await repo.pending());
  }
  @override void initState(){super.initState();data=load();}
  @override void didUpdateWidget(covariant BrokerWalletPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)){
      generation++;busy=false;uncertain=false;data=load();
    }
  }
  Future<void> request(WalletBalance balance,WithdrawalIntent? pending)async{
    if(busy||(uncertain&&pending==null))return;
    final g=generation,repo=widget.repository;
    setState(()=>busy=true);
    try{
      final selection=pending==null?await widget.pickWithdrawal?.call(balance):null;
      if(pending==null&&selection==null)return;
      if(!mounted||g!=generation)return;
      final amount=pending?.amountCents??selection!.$2;
      final accepted=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:Text(pending==null?'Confirm withdrawal request':'Retry original request'),
        content:Text('USD ${walletMoney(walletCents(amount))}\n${selection?.$1.maskedLabel??"Original verified destination"}\nA request may place funds on hold. Approval does not mean bank payout.'),
        actions:[
          ShehnatButton(label:'Cancel',variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
          ShehnatButton(label:'Confirm',onPressed:()=>Navigator.pop(c,true)),
        ]));
      if(accepted!=true||!mounted||g!=generation)return;
      if(pending!=null){await repo.retry();}else{await repo.request(selection!.$1,amount);}
      if(mounted&&g==generation)setState((){uncertain=false;data=load();});
    }catch(_){
      if(mounted&&g==generation)setState((){uncertain=true;data=load();});
    }finally{if(mounted&&g==generation)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>FutureBuilder<(WalletBalance,WithdrawalPage,WithdrawalIntent?)>(
    key:ObjectKey(widget.repository),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Wallet unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=load()))));
      final (balance,history,pending)=s.data!;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Wallet',subtitle:'Shared customer wallet across eligible roles'),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Balances',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final e in {'Wallet balance':balance.balance,'Withdrawal hold':balance.withdrawalHold,
            'Compliance hold':balance.complianceHold}.entries)
            ShehnatMoneyRow(label:e.key,amount:walletMoney(e.value),currency:'USD',asOf:'Latest refresh',source:'Server ledger balance'),
          const ShehnatCallout(message:'Held funds are separate accounts; do not subtract holds from the wallet balance again.'),
          if(balance.restricted||!balance.enabled)const ShehnatCallout(message:'Withdrawal requests are restricted or financial execution is disabled.'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        if(uncertain||pending!=null)const ShehnatCallout(message:'Previous request requires reconciliation. Do not initiate another withdrawal.'),
        ShehnatButton(label:pending==null?'Request withdrawal':'Retry original request',loading:busy,
          onPressed:!busy&&(pending!=null||(!uncertain&&balance.canRequest(BigInt.one)&&widget.pickWithdrawal!=null))
            ?()=>request(balance,pending):null),
        if(widget.pickWithdrawal==null&&pending==null)
          const ShehnatCallout(message:'Withdrawal requires a verified bank destination selector. Bank management and top-up are unavailable until approved APIs are connected.'),
        if(!history.externalPayoutEnabled)const ShehnatCallout(message:'External bank payout is disabled. Approval alone is not payment.'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:busy?null:()=>setState(()=>data=load())),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Withdrawal history',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final r in history.items)Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space2),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('USD ${walletMoney(r.amount)} · ${r.status}'),
              Text('${r.bankName??"Verified bank"} •••• ${r.lastFour??"----"}'),
              Text('Hold: ${r.holdStatus} · Finance: ${r.financeApproved?"approved":"not recorded"}'),
              if(r.ownerApproved)const Text('Owner approval recorded'),
              Text(r.createdAt.toIso8601String()),
            ])),
          if(history.items.isEmpty)const Text('No withdrawal requests'),
          if(history.hasMore)const Text('Showing latest 100 requests.'),
        ])),
      ]);
    });
}

class WalletTransactionsPage extends StatefulWidget{
  const WalletTransactionsPage({super.key,required this.repository});
  final WalletRepository repository;
  @override State<WalletTransactionsPage> createState()=>_WalletTransactionsPageState();
}
class _WalletTransactionsPageState extends State<WalletTransactionsPage>{
  List<WalletTransaction> items=[];String? cursor,direction;bool busy=false,error=false;
  int generation=0;
  @override void initState(){super.initState();_fetch(reset:true);}
  @override void didUpdateWidget(covariant WalletTransactionsPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository))_fetch(reset:true);
  }
  Future<void> _fetch({required bool reset})async{
    if(!reset&&(busy||cursor==null))return;
    final g=++generation,repo=widget.repository;
    setState((){busy=true;error=false;if(reset){items=[];cursor=null;}});
    try{
      final page=await repo.transactions(cursor:reset?null:cursor,direction:direction);
      if(!mounted||g!=generation)return;
      final existing=items.map((e)=>e.id).toSet();
      if(page.items.any((e)=>existing.contains(e.id)))throw StateError('Overlapping history; refresh');
      setState((){items=[...items,...page.items];cursor=page.nextCursor;});
    }catch(_){if(mounted&&g==generation)setState(()=>error=true);}
    finally{if(mounted&&g==generation)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
    const ShehnatDocHeader(title:'Wallet statement',subtitle:'Posted wallet ledger entries only'),
    Wrap(spacing:ShehnatSpace.space1,children:[
      for(final d in <String?>[null,'credit','debit'])ChoiceChip(label:Text(d??'All'),selected:direction==d,
        onSelected:(_){direction=d;_fetch(reset:true);}),
    ]),
    if(error)const ShehnatCallout(message:'Could not load transactions. Refresh to restart the statement.'),
    ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:()=>_fetch(reset:true)),
    for(final t in items)ShehnatMoneyRow(label:t.kind.replaceAll('_',' '),amount:walletMoney(t.amount),
      currency:'USD',asOf:t.postedAt.toIso8601String(),source:'Posted wallet ledger'),
    if(busy)const Center(child:CircularProgressIndicator()),
    if(!busy&&!error&&items.isEmpty)const ShehnatEmptyState(title:'No matching transactions'),
    if(cursor!=null)ShehnatButton(label:'Load more',loading:busy,onPressed:busy||error?null:()=>_fetch(reset:false)),
    const ShehnatCallout(message:'This is a paginated online transaction view, not a certified statement or export.'),
  ]);
}
