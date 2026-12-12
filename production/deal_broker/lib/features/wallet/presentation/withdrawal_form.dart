import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/wallet.dart';
class WithdrawalForm extends StatefulWidget{
 const WithdrawalForm({super.key,required this.balance,required this.destinations});
 final WalletBalance balance;final List<VerifiedDestination> destinations;
 @override State<WithdrawalForm> createState()=>_WithdrawalFormState();
}
class _WithdrawalFormState extends State<WithdrawalForm>{
 final amount=TextEditingController();String? selected,error;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void dispose(){amount.dispose();super.dispose();}
 void review(){
   try{
     final d=widget.destinations.singleWhere((d)=>d.id==selected),cents=amount.text.trim();
     if(!widget.balance.canRequest(walletCents(cents)))throw StateError('Amount unavailable');
     Navigator.pop(context,(d,cents));
   }catch(_){setState(()=>error=tr('Select a verified destination and valid amount.','اختر وجهة موثقة ومبلغاً صالحاً.'));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(tr('Withdrawal request','طلب سحب'))),body:ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
   Text('${tr('Available wallet USD','المتاح بالدولار')}: ${walletMoney(widget.balance.balance)}'),
   DropdownButtonFormField<String>(value:selected,isExpanded:true,items:widget.destinations.map((d)=>DropdownMenuItem(value:d.id,child:Text(d.maskedLabel))).toList(),onChanged:(v)=>setState(()=>selected=v)),
   ShehnatTextField(label:tr('Amount in USD cents','المبلغ بالسنت الأمريكي'),controller:amount,keyboardType:TextInputType.number),
   ShehnatCallout(message:tr('Funds may be held. Approval is not a bank payout.','قد يتم حجز الأموال. الموافقة ليست دفعة مصرفية.')),
   if(error!=null)ShehnatCallout(message:error!),
   ShehnatButton(label:tr('Review','مراجعة'),onPressed:widget.destinations.isEmpty||!widget.balance.enabled?null:review),
 ]));
}
