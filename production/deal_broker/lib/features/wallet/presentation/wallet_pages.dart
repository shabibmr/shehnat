import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/wallet.dart';
import '../data/wallet_repository.dart';
import 'withdrawal_form.dart';
import 'bloc/wallet_bloc.dart';
import 'bloc/wallet_event.dart';
import 'bloc/wallet_state.dart';
typedef WithdrawalPicker=Future<(VerifiedDestination,String)?> Function(WalletBalance balance);
class BrokerWalletPage extends StatelessWidget{
 const BrokerWalletPage({super.key,required this.repository,this.pickWithdrawal,this.destinations=const []});
 final WalletRepository repository;final WithdrawalPicker? pickWithdrawal;final List<VerifiedDestination> destinations;
 @override Widget build(BuildContext context)=>BlocProvider(key:ObjectKey(repository),create:(_)=>WalletBloc(repository)..add(const WalletRefresh()),child:_WalletBody(pickWithdrawal:pickWithdrawal,destinations:destinations));
}
class _WalletBody extends StatefulWidget{
 const _WalletBody({this.pickWithdrawal,required this.destinations});final WithdrawalPicker? pickWithdrawal;final List<VerifiedDestination> destinations;
 @override State<_WalletBody> createState()=>_WalletBodyState();
}
class _WalletBodyState extends State<_WalletBody>{
 bool reviewing=false;String? error;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 Future<void> request(WalletState s)async{
   if(reviewing)return;final bloc=context.read<WalletBloc>(),pending=s.pending,balance=s.balance!;
   setState(()=>reviewing=true);
   try{
     (VerifiedDestination,String)? selected;
     if(pending==null){
       selected=widget.pickWithdrawal!=null?await widget.pickWithdrawal!(balance):await Navigator.push<(VerifiedDestination,String)>(context,MaterialPageRoute(builder:(_)=>WithdrawalForm(balance:balance,destinations:widget.destinations.where((d)=>d.partyId==bloc.repo.partyId).toList())));
       if(selected==null)return;
     }
     if(!mounted||bloc.isClosed||!bloc.repo.isCurrent)return;
     final amount=pending?.amountCents??selected!.$2,label=pending?.maskedLabel??selected?.$1.maskedLabel??tr('Saved destination reference','مرجع الوجهة المحفوظة');
     final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(pending==null?tr('Confirm withdrawal','تأكيد السحب'):tr('Retry original request','إعادة الطلب الأصلي')),
       content:Text('USD ${walletMoney(walletCents(amount))}\n$label\n${pending?.bankId??selected!.$1.id}\n'+tr('Funds may be held; approval is not payout.','قد يتم حجز الأموال؛ الموافقة ليست دفعاً.')),
       actions:[ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),ShehnatButton(label:tr('Confirm','تأكيد'),onPressed:()=>Navigator.pop(c,true))]));
     if(ok==true&&mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state,s))bloc.add(pending==null?WalletRequest(selected!.$1,amount):WalletRetry(pending));
   }catch(_){if(mounted)setState(()=>error=tr('Request preparation unavailable.','إعداد الطلب غير متاح.'));}
   finally{if(mounted)setState(()=>reviewing=false);}
 }
 @override Widget build(BuildContext context)=>BlocBuilder<WalletBloc,WalletState>(builder:(c,s){
   final bloc=c.read<WalletBloc>(),b=s.balance;
   if(b==null)return Center(child:s.busy?const CircularProgressIndicator():ShehnatEmptyState(title:tr('Wallet unavailable','المحفظة غير متاحة'),action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const WalletRefresh()))));
   final enabled=s.storageReady&&!reviewing&&!s.busy&&bloc.repo.isCurrent;
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Shared customer wallet','محفظة العميل المشتركة')),
     ShehnatPanel(title:tr('Balances','الأرصدة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final x in {tr('Wallet balance','رصيد المحفظة'):b.balance,tr('Withdrawal hold','حجز السحب'):b.withdrawalHold,tr('Compliance hold','حجز الامتثال'):b.complianceHold}.entries)
         ShehnatMoneyRow(label:x.key,amount:walletMoney(x.value),currency:'USD',asOf:'Latest refresh',source:'Server ledger balance'),
       ShehnatCallout(message:tr('Holds are separate accounts and are not deducted twice.','الحجوزات حسابات منفصلة ولا تخصم مرتين.')),
       if(!b.withdrawalGateKnown)ShehnatCallout(message:tr('Withdrawal eligibility gate unavailable; new requests disabled.','بوابة أهلية السحب غير متاحة؛ الطلبات الجديدة معطلة.')),
       if(b.withdrawalGateKnown&&!b.enabled||b.restricted)ShehnatCallout(message:tr('Withdrawal requests disabled or restricted.','طلبات السحب معطلة أو مقيدة.')),
     ])),
     if(error!=null)ShehnatCallout(message:error!),
     if(!s.storageReady)ShehnatCallout(message:tr('Durable secure storage unavailable; requests disabled.','التخزين الآمن الدائم غير متاح؛ الطلبات معطلة.')),
     if(s.uncertain||s.pending!=null)ShehnatCallout(message:tr('Previous request requires reconciliation; do not create another.','الطلب السابق يحتاج إلى تسوية؛ لا تنشئ طلباً آخر.')),
     ShehnatButton(label:s.pending==null?tr('Request withdrawal','طلب سحب'):tr('Retry original request','إعادة الطلب الأصلي'),onPressed:enabled&&(s.pending!=null||(!s.uncertain&&b.canRequest(BigInt.one)&&(widget.pickWithdrawal!=null||widget.destinations.any((d)=>d.partyId==bloc.repo.partyId))))?()=>request(s):null),
     if(widget.pickWithdrawal==null&&widget.destinations.isEmpty)ShehnatCallout(message:tr('Verified bank destination API unavailable.','واجهة وجهة البنك الموثقة غير متاحة.')),
     ShehnatCallout(message:tr('Top-up and bank account management require approved providers.','الشحن وإدارة الحسابات المصرفية يتطلبان مزودين معتمدين.')),
     if(!s.externalPayoutEnabled)ShehnatCallout(message:tr('External bank payout disabled. Approval is not payment.','الدفع المصرفي الخارجي معطل. الموافقة ليست دفعاً.')),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:reviewing?null:()=>bloc.add(const WalletRefresh())),
     ShehnatPanel(title:tr('Withdrawal history','سجل السحب'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final r in s.rows)ShehnatPanel(title:'USD ${walletMoney(r.amount)} · ${r.status}',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text('${r.bankName??tr('Verified bank','بنك موثق')} •••• ${r.lastFour??"----"}'),Text('${tr('Hold','الحجز')}: ${r.holdStatus}'),
         Text('${tr('Finance approval','موافقة المالية')}: ${r.financeApproved?tr('Recorded','مسجلة'):tr('Not recorded','غير مسجلة')}'),
         Text('${tr('Owner approval','موافقة المالك')}: ${r.ownerApproved?tr('Recorded','مسجلة'):r.ownerApprovalRequired?tr('Required','مطلوبة'):tr('Not required by amount','غير مطلوبة حسب المبلغ')}'),
         Text(r.createdAt.toIso8601String()),SelectableText(r.id),
       ])),
       if(s.rows.isEmpty)ShehnatEmptyState(title:tr('No withdrawal requests','لا توجد طلبات سحب')),
       if(s.hasMore)ShehnatButton(label:tr('Load more','تحميل المزيد'),onPressed:reviewing?null:()=>bloc.add(const WalletMoreWithdrawals())),
     ])),
     if(s.receipts.isNotEmpty)ShehnatPanel(title:tr('Saved request receipts','إيصالات الطلبات المحفوظة'),child:Column(children:[
       for(final r in s.receipts)Text('${r.receipt.id} · ${r.receipt.status} · USD ${walletMoney(walletCents(r.intent.amountCents))}'),
       ShehnatCallout(message:tr('Historical acknowledgements, not current payout status.','إقرارات تاريخية وليست حالة دفع حالية.')),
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
  List<WalletTransaction> items=[];String? cursor,direction,kind;DateTime? from,until;final kindController=TextEditingController();bool busy=false,error=false;
  int generation=0;
  @override void initState(){super.initState();_fetch(reset:true);}
  @override void dispose(){kindController.dispose();super.dispose();}
  @override void didUpdateWidget(covariant WalletTransactionsPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository))_fetch(reset:true);
  }
  Future<void> _fetch({required bool reset})async{
    if(!reset&&(busy||cursor==null))return;
    final g=++generation,repo=widget.repository;
    setState((){busy=true;error=false;if(reset){items=[];cursor=null;}});
    try{
      final page=await repo.transactions(cursor:reset?null:cursor,direction:direction,kind:kind);
      if(!mounted||g!=generation||!repo.isCurrent)return;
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
    ShehnatTextField(label:'Transaction type (exact server code)',controller:kindController),
    ShehnatButton(label:'Apply type filter',onPressed:(){kind=kindController.text.trim().isEmpty?null:kindController.text.trim();_fetch(reset:true);}),
    ShehnatButton(label:'Filter loaded entries by UTC dates',onPressed:()async{
      final range=await showDateRangePicker(context:context,firstDate:DateTime(2000),lastDate:DateTime.now());
      if(range!=null&&mounted)setState((){from=DateTime.utc(range.start.year,range.start.month,range.start.day);until=DateTime.utc(range.end.year,range.end.month,range.end.day+1);});
    }),
    if(from!=null)ShehnatButton(label:'Clear date filter',onPressed:()=>setState((){from=null;until=null;})),
    if(from!=null)const ShehnatCallout(message:'Date filter applies only to loaded entries. Load all pages for a broader view; server UUID cursor is not chronological.'),
    for(final t in filterWalletDates(items,from:from,until:until))ShehnatMoneyRow(label:t.kind.replaceAll('_',' '),amount:walletMoney(t.amount),
      currency:'USD',asOf:t.postedAt.toIso8601String(),source:'Posted wallet ledger'),
    if(busy)const Center(child:CircularProgressIndicator()),
    if(!busy&&!error&&items.isEmpty)const ShehnatEmptyState(title:'No matching transactions'),
    if(cursor!=null)ShehnatButton(label:'Load more',loading:busy,onPressed:busy||error?null:()=>_fetch(reset:false)),
    const ShehnatCallout(message:'This is a paginated online transaction view, not a certified statement or export.'),
  ]);
}
