import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../data/listing_review_repository.dart';
import '../domain/listing_review.dart';
import 'bloc/review_bloc.dart';
import 'bloc/review_event.dart';
import 'bloc/review_state.dart';

class ListingReviewPage extends StatelessWidget{
 const ListingReviewPage({super.key,required this.repository,required this.listingId,required this.onEdit});
 final ListingReviewRepository repository;final String listingId;final VoidCallback onEdit;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,listingId)),
   create:(_)=>ReviewBloc(repository,listingId)..add(const ReviewLoad()),
   child:_ReviewBody(onEdit:onEdit));
}
class _ReviewBody extends StatefulWidget{
 const _ReviewBody({required this.onEdit});final VoidCallback onEdit;
 @override State<_ReviewBody> createState()=>_ReviewBodyState();
}
class _ReviewBodyState extends State<_ReviewBody>{
 final reason=TextEditingController();Timer? clock;bool confirming=false;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void initState(){super.initState();clock=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
 @override void dispose(){clock?.cancel();reason.dispose();super.dispose();}
 Future<void> confirm(ReviewSnapshot s,ReviewEvent event,String title,String message)async{
   if(confirming)return;
   final bloc=context.read<ReviewBloc>();
   setState(()=>confirming=true);
   try{
     final accepted=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(title),content:Text(message),actions:[
       ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
       ShehnatButton(label:tr('Confirm','تأكيد'),onPressed:()=>Navigator.pop(c,true))]));
     if(accepted==true&&mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state.snapshot,s))bloc.add(event);
   }finally{if(mounted)setState(()=>confirming=false);}
 }
 bool comparable(ReviewSnapshot s,RevisedOffer o){
   try{TermsComparison(s,o);return true;}catch(_){return false;}
 }
 Widget comparison(ReviewSnapshot s,RevisedOffer o){
   final TermsComparison diff;
   try{diff=TermsComparison(s,o);}catch(_){return ShehnatCallout(message:tr('Original revision unavailable for comparison.','النسخة الأصلية غير متاحة للمقارنة.'));}
   return ShehnatDataTable(caption:tr('Current and proposed terms','الشروط الحالية والمقترحة'),
     columns:[DataColumn(label:Text(tr('Term','البند'))),DataColumn(label:Text(tr('Current','الحالي'))),DataColumn(label:Text(tr('Proposed','المقترح')))],
     rows:[
       for(final row in [
         [tr('Capital share','حصة رأس المال'),'${diff.originalCapital}%','${o.capital}%'],
         [tr('Investor profit share','حصة أرباح المستثمر'),'${diff.originalProfit}%','${o.profit}%'],
         [tr('Minimum USD','الحد الأدنى بالدولار'),reviewMoney(diff.originalMinimum),reviewMoney(o.minimum)],
         [tr('Indicative capital USD','رأس المال التقديري'),reviewMoney(diff.oldCapitalEstimate.toString()),reviewMoney(diff.newCapitalEstimate.toString())],
       ])DataRow(cells:row.map((v)=>DataCell(Text(v))).toList()),
     ]);
 }
 @override Widget build(BuildContext context)=>BlocConsumer<ReviewBloc,ReviewState>(listener:(c,s){
   if(s.edit&&c.read<ReviewBloc>().repo.isCurrent)widget.onEdit();
 },builder:(c,state){
   final bloc=c.read<ReviewBloc>(),s=state.snapshot;
   if(!bloc.repo.isCurrent)return Center(child:ShehnatEmptyState(title:tr('Review unavailable','المراجعة غير متاحة')));
   if(s==null){return Center(child:state.busy?const CircularProgressIndicator():ShehnatEmptyState(
     title:tr('Review unavailable','المراجعة غير متاحة'),action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const ReviewLoad()))));}
   final l=s.lifecycle,now=DateTime.now().toUtc(),enabled=state.canWrite&&!state.busy&&!state.requiresRefresh&&!confirming&&bloc.repo.isCurrent;
   final plan=s.detail['plan'],row=s.detail['listing'] as Map;
   final locked=const {'approved','live','completed'}.contains(l.status);
   final approved=locked&&plan is Map&&plan['id']!=null&&plan['id']==row['approved_version_id'];
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Listing review','مراجعة الصفقة'),subtitle:'${tr('Revision','النسخة')} ${l.revision} · ${l.status}'),
     if(state.busy)const LinearProgressIndicator(),
     if(state.requiresRefresh)ShehnatCallout(message:tr('Outcome uncertain or state changed. Refresh before any action.','النتيجة غير مؤكدة أو تغيرت الحالة. حدّث قبل أي إجراء.')),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:state.busy||confirming?null:()=>bloc.add(const ReviewLoad())),
     if(locked&&!approved)ShehnatCallout(message:tr('Approved revision unavailable.','النسخة المعتمدة غير متاحة.')),
     if(approved)ShehnatPanel(title:tr('Approved listing (locked)','الصفقة المعتمدة (مقفلة)'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(plan['name'] as String),
       Text('${tr('Capital share','حصة رأس المال')}: ${plan['manager_capital_pct']}%'),
       Text('${tr('Investor profit share','حصة أرباح المستثمر')}: ${plan['investor_profit_pct']}%'),
       for(final e in {tr('Minimum investment','الحد الأدنى'):plan['minimum_investment_cents'],tr('Funding target','هدف التمويل'):plan['funding_target_cents'],tr('Expected sales','المبيعات المتوقعة'):plan['expected_sale_cents']}.entries)
         ShehnatMoneyRow(label:e.key,amount:reviewMoney(reviewCents(e.value)),currency:'USD',asOf:'Revision ${l.revision}',source:'Approved plan'),
       if(l.status=='approved')...[
         if(s.approvedDeposit case final deposit?)
           ShehnatMoneyRow(label:deposit.waived?tr('Approved manager deposit (waived)','إيداع المدير المعتمد (معفى)'):tr('Approved manager deposit requirement','متطلب إيداع المدير المعتمد'),
             amount:reviewMoney(deposit.cents),currency:'USD',asOf:'Revision ${l.revision}',source:'Server funding disclosure')
         else ShehnatCallout(message:tr('Approved deposit disclosure unavailable. No amount is inferred.','بيانات الإيداع المعتمد غير متاحة. لا يتم افتراض أي مبلغ.')),
         ShehnatCallout(message:tr('Deposit requirement is not a payment instruction or withdrawal eligibility.','متطلب الإيداع ليس تعليمات دفع أو إثبات أهلية السحب.')),
       ],
       if(l.deadline!=null)Text('${tr('Deposit deadline UTC','موعد الإيداع UTC')}: ${l.deadline!.toIso8601String()}'),
       if(l.deadline!=null&&!l.deadline!.isAfter(now))ShehnatCallout(message:tr('Deadline reached. Refresh authoritative funding status.','انتهى الموعد. حدّث حالة التمويل.')),
       for(final party in (s.detail['parties'] as List).whereType<Map>())if(party['counterparty_name']!=null)Text('${party['role_code']}: ${party['counterparty_name']}'),
       for(final sh in (s.detail['shipments'] as List).whereType<Map>())ShehnatPanel(title:sh['name'] as String,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text('${tr('Start days','أيام البدء')}: ${sh['planned_start_days']}'),
         for(final it in (sh['items'] as List).whereType<Map>())Text('${it['description']} · ${it['quantity']} ${it['unit']}'),
         for(final st in (sh['steps'] as List).whereType<Map>())Text('${st['sequence_no']}. ${st['name']} · ${st['owner_kind']} · ${st['planned_duration_days']} days · stage ${st['stage_no']??'-'}'),
       ])),
       for(final e in (s.detail['evidence'] as List).whereType<Map>())Text('${tr('Evidence version','نسخة المستند')}: ${e['document_version_id']}'),
     ])),
     for(final o in s.offers)ShehnatPanel(title:'${tr('Revised terms','الشروط المعدلة')} · ${o.revision}',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(o.reason),Text('${o.capital}% · ${o.profit}% · USD ${reviewMoney(o.minimum)}'),
       Text('${tr('Expiry UTC','انتهاء العرض UTC')}: ${o.expires.toIso8601String()}'),
       if(o.decision!=null)Text('${tr('Response','الرد')}: ${o.decision}'),
       if(o.actionable(l,now))...[
         comparison(s,o),
         ShehnatCallout(message:tr('Capital estimate excludes waivers and is not a deposit obligation or investor return. Acceptance starts fresh approval.','تقدير رأس المال لا يشمل الإعفاءات ولا يمثل التزاماً أو عائداً. القبول يبدأ موافقة جديدة.')),
         for(final accept in [true,false])ShehnatButton(label:accept?tr('Accept terms','قبول الشروط'):tr('Decline terms','رفض الشروط'),
           variant:accept?ShehnatButtonVariant.primary:ShehnatButtonVariant.secondary,
           onPressed:enabled&&bloc.repo.allowTerms&&comparable(s,o)?()=>confirm(s,ReviewRespond(s,o,accept),accept?tr('Accept revised terms?','قبول الشروط المعدلة؟'):tr('Decline revised terms?','رفض الشروط المعدلة؟'),
             '${o.reason}\n${o.capital}% · ${o.profit}% · USD ${reviewMoney(o.minimum)}'):null),
       ]else if(o.decision==null)Text(!o.expires.isAfter(now)?tr('Offer expired — refresh before further action','انتهت صلاحية العرض — حدّث قبل أي إجراء'):tr('Offer no longer actionable','العرض غير متاح للإجراء')),
     ])),
     if(l.returned&&l.walletShort!=null)ShehnatCallout(message:tr('Your Wallet was USD ${reviewMoney(l.walletShort!)} short of your contribution. Add money, then submit again.','كان رصيد محفظتك أقل من مساهمتك بمقدار ${reviewMoney(l.walletShort!)} دولار. أضف المبلغ ثم أعد الإرسال.')),
     if(l.returned&&!s.hasPendingOffer(now))ShehnatButton(label:tr('Reopen for correction','إعادة فتح للتصحيح'),
       onPressed:enabled?()=>confirm(s,ReviewReopen(s),tr('Reopen listing?','إعادة فتح الصفقة؟'),tr('Reopen changes the server status to draft. A new revision is required before resubmission; planning writes may still be unavailable.','تعود الصفقة إلى المسودة. يلزم حفظ نسخة جديدة قبل إعادة الإرسال؛ قد لا يكون تحرير الخطة متاحاً بعد.')):null),
     if(l.status=='draft'&&enabled)ShehnatButton(label:tr('Open draft editor','فتح محرر المسودة'),onPressed:widget.onEdit),
     if(l.status=='rejected')ShehnatCallout(message:tr('Final rejection. Correction unavailable.','رفض نهائي. التصحيح غير متاح.')),
     ShehnatPanel(title:tr('Status history','سجل الحالة'),child:Column(children:[
       ShehnatTimeline(steps:state.history.map((e)=>ShehnatMilestone(title:'${e.previous??'Created'} → ${e.next}',state:ShehnatStepState.done,detail:e.createdAt.toIso8601String())).toList()),
       if(state.hasMore)ShehnatButton(label:tr('Load more','تحميل المزيد'),variant:ShehnatButtonVariant.secondary,onPressed:state.busy||state.requiresRefresh?null:()=>bloc.add(const ReviewMore())),
       ShehnatCallout(message:tr('Full reviewer comments and historical revision contents are not exposed by this API.','التعليقات الكاملة ومحتوى النسخ التاريخية غير متاحة عبر الواجهة.')),
     ])),
     if(l.mayWithdraw&&bloc.repo.allowWithdraw)ShehnatPanel(title:tr('Withdraw listing','سحب الصفقة'),child:Column(children:[
       ShehnatCallout(message:tr('Status alone does not establish eligibility. The server checks contributions and review state; withdrawal is not a refund or deletion.','الحالة وحدها لا تحدد الأهلية. يتحقق الخادم من المساهمات والمراجعة. السحب ليس استرداداً أو حذفاً.')),
       ShehnatTextField(label:tr('Reason','السبب'),controller:reason,enabled:enabled),
       ShehnatButton(label:tr('Request withdrawal','طلب السحب'),variant:ShehnatButtonVariant.danger,onPressed:enabled?(){
         final text=reason.text.trim();if(text.isEmpty||text.length>1000)return;
         confirm(s,ReviewWithdraw(s,text),tr('Withdraw listing?','سحب الصفقة؟'),text);
       }:null),
     ])),
   ]);
 });
}
