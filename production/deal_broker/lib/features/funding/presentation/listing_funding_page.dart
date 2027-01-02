import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../domain/funding.dart';
import '../data/funding_repository.dart';
import 'bloc/funding_bloc.dart';
import 'bloc/funding_event.dart';
import 'bloc/funding_state.dart';
class ListingFundingPage extends StatelessWidget{
 const ListingFundingPage({super.key,required this.repository,required this.listingId});
 final FundingRepository repository;final String listingId;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,listingId)),
   create:(_)=>FundingBloc(repository,listingId)..add(const FundingLoad()),child:const _FundingBody());
}
class _FundingBody extends StatefulWidget{
 const _FundingBody();
 @override State<_FundingBody> createState()=>_FundingBodyState();
}
class _FundingBodyState extends State<_FundingBody>{
 Timer? clock;bool confirming=false;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void initState(){super.initState();clock=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
 @override void dispose(){clock?.cancel();super.dispose();}
 Future<void> confirm(FundingState state)async{
   if(confirming)return;
   final bloc=context.read<FundingBloc>(),s=state.snapshot!,pending=state.pending;
   setState(()=>confirming=true);
   try{
     final amount=pending==null?s.progress.deposit:fundingCents(pending.amountCents);
     final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
       title:Text(pending==null?tr('Confirm wallet deposit','تأكيد إيداع المحفظة'):tr('Retry original deposit','إعادة محاولة الإيداع الأصلي')),
       content:Text('${s.progress.id}\nUSD ${fundingMoney(amount)}\n${pending==null?
         tr('Exact required deposit from your wallet.','الإيداع المطلوب من محفظتك.'):
         tr('Same saved amount and payment key. Server will reconcile or reject.','نفس المبلغ ومفتاح الدفع المحفوظين. يتحقق الخادم أو يرفض.')}'),
       actions:[ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
         ShehnatButton(label:tr('Confirm','تأكيد'),onPressed:()=>Navigator.pop(c,true))]));
     if(ok==true&&mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state,state)){
       if(pending==null){if(s.canDeposit(DateTime.now()))bloc.add(FundingPay(s));}
       else{bloc.add(FundingRetry(pending));}
     }
   }finally{if(mounted)setState(()=>confirming=false);}
 }
 @override Widget build(BuildContext context)=>BlocBuilder<FundingBloc,FundingState>(builder:(c,state){
   final bloc=c.read<FundingBloc>(),s=state.snapshot;
   if(!bloc.repo.isCurrent)return Center(child:ShehnatEmptyState(title:tr('Funding unavailable','التمويل غير متاح')));
   if(s==null){return Center(child:state.busy?const CircularProgressIndicator():ShehnatEmptyState(title:tr('Funding unavailable','التمويل غير متاح'),
     body:tr('Payment storage or server state unavailable. No payment can be initiated.','تخزين الدفع أو حالة الخادم غير متاحة. لا يمكن بدء الدفع.'),
     action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const FundingLoad()))));}
   final f=s.progress,asOf=s.loadedAt.toUtc().toIso8601String(),now=DateTime.now();
   final enabled=state.canWrite&&!state.busy&&!confirming&&bloc.repo.isCurrent;
   final pending=state.pending,receipt=state.confirmed;
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Capital and funding','رأس المال والتمويل'),subtitle:f.status),
     if(!bloc.repo.allowWrites)ShehnatCallout(message:tr('Read-only funding. Deposit execution is not enabled.','تمويل للقراءة فقط. تنفيذ الإيداع غير متاح.')),
     if(state.busy)const LinearProgressIndicator(),
     BrokerHeroCard(
       child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Row(children:[
           Expanded(child:Text(tr('Net funding raised','صافي التمويل'),
             style:Theme.of(context).textTheme.bodySmall?.copyWith(color:Colors.white.withValues(alpha:0.82)))),
           Text('${(f.progress*100).round()}%',
             style:Theme.of(context).textTheme.titleMedium?.copyWith(color:BrokerLedgerColors.goldOnBrand,fontWeight:FontWeight.w700,fontFeatures:const [FontFeature.tabularFigures()])),
         ]),
         const SizedBox(height:4),
         Text('USD ${fundingMoney(f.raised)}',
           style:Theme.of(context).textTheme.headlineSmall?.copyWith(color:Colors.white,fontWeight:FontWeight.w700,fontFeatures:const [FontFeature.tabularFigures()])),
         const SizedBox(height:10),
         ClipRRect(
           borderRadius:BorderRadius.circular(999),
           child:LinearProgressIndicator(
             value:f.progress,
             minHeight:8,
             backgroundColor:Colors.white.withValues(alpha:0.18),
             valueColor:const AlwaysStoppedAnimation<Color>(BrokerLedgerColors.goldOnBrand),
             semanticsLabel:tr('Funding progress','تقدم التمويل'),
           ),
         ),
         const SizedBox(height:8),
         Text('Target: USD ${fundingMoney(f.target)}',
           style:Theme.of(context).textTheme.labelSmall?.copyWith(color:Colors.white.withValues(alpha:0.78),fontFeatures:const [FontFeature.tabularFigures()])),
       ]),
     ),
     const SizedBox(height:ShehnatSpace.space2),
     ShehnatPanel(title:tr('Funding progress','تقدم التمويل'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final e in {tr('Target','الهدف'):f.target,tr('Remaining','المتبقي'):f.remaining,tr('Required manager deposit','إيداع المدير المطلوب'):f.deposit}.entries)
         ShehnatMoneyRow(label:e.key,amount:fundingMoney(e.value),currency:'USD',asOf:asOf,source:'Server'),
       Text(f.status=='live'?tr('Published — live','منشورة — نشطة'):tr('Server listing status: ','حالة الصفقة: ')+f.status),
       if(f.fullyRaised)ShehnatCallout(message:tr('Target reached. Shipment release and activation still require separate authorization.','تم بلوغ الهدف. بدء الشحن يتطلب موافقة منفصلة.')),
       if(s.deadline!=null)Text('${tr('Deposit deadline UTC','موعد الإيداع UTC')}: ${s.deadline!.toIso8601String()}'),
       if(s.overdue(now))ShehnatCallout(message:tr('Deadline reached. Refresh server status.','انتهى الموعد. حدّث حالة الخادم.')),
     ])),
     if(f.waived)ShehnatPanel(title:tr('Approved shareholder waiver','إعفاء المساهم المعتمد'),child:Column(children:[
       ShehnatCallout(message:tr('No manager payment or waiver override.','لا يوجد دفع من المدير أو تجاوز للإعفاء.')),
       if(f.standIn!=null)ShehnatMoneyRow(label:tr('Approved Treasury stand-in','بديل الخزينة المعتمد'),amount:fundingMoney(f.standIn!),currency:'USD',asOf:asOf,source:'Approved disclosure'),
       ShehnatCallout(message:tr('Actual Treasury payment and refund breakdown are unavailable.','تفاصيل دفع الخزينة والاسترداد غير متاحة.')),
     ]))else ShehnatPanel(title:tr('Wallet deposit','إيداع المحفظة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       if(s.wallet!=null)ShehnatMoneyRow(label:tr('Wallet balance','رصيد المحفظة'),amount:fundingMoney(s.wallet!.balance),currency:'USD',asOf:asOf,source:'Server wallet'),
       if(s.shortfall!=null&&s.shortfall!>BigInt.zero)Text('${tr('Shortfall USD','العجز بالدولار')}: ${fundingMoney(s.shortfall!)}'),
       if(s.wallet?.enabled!=true||s.wallet?.restricted!=false)ShehnatCallout(message:tr('Financial execution unavailable or restricted.','التنفيذ المالي غير متاح أو مقيد.')),
       if(state.uncertain||pending!=null)ShehnatCallout(message:tr('Previous payment requires reconciliation. Do not start another.','الدفع السابق يتطلب تسوية. لا تبدأ دفعاً جديداً.')),
       if(receipt!=null)ShehnatPanel(title:tr('Saved deposit receipt','إيصال الإيداع المحفوظ'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text('USD ${fundingMoney(fundingCents(receipt.intent.amountCents))}'),
         SelectableText(receipt.receipt.contributionId),SelectableText(receipt.receipt.journalId),
         ShehnatCallout(message:tr('Receipt confirms a historical payment, not current refund or escrow status.','الإيصال يؤكد دفعاً سابقاً وليس حالة الاسترداد أو الضمان الحالية.')),
       ])),
       if(bloc.repo.allowWrites)ShehnatButton(label:pending==null?tr('Pay required deposit','دفع الإيداع المطلوب'):tr('Retry original deposit','إعادة محاولة الإيداع الأصلي'),
         loading:state.busy,onPressed:enabled&&receipt==null&&(pending!=null?s.wallet?.enabled==true&&s.wallet?.restricted==false:!state.uncertain&&s.canDeposit(now))?()=>confirm(state):null),
     ])),
     if(const {'cancelled','withdrawn'}.contains(f.status))ShehnatCallout(message:tr('Listing closed. Refund status requires an authoritative read model.','الصفقة مغلقة. حالة الاسترداد تتطلب بيانات الخادم.')),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:state.busy||confirming?null:()=>bloc.add(const FundingLoad())),
   ]);
 });
}
