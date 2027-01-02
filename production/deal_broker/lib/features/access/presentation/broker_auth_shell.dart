import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../app.dart';
import '../../../core/ui/broker_ledger.dart';
import '../data/broker_identity.dart';
import '../data/broker_access_repository.dart';
import '../../onboarding/data/onboarding_repository.dart';
import '../../onboarding/presentation/broker_onboarding_page.dart';

class BrokerAuthShell extends StatefulWidget{
  const BrokerAuthShell({super.key,required this.identity});
  final BrokerIdentity identity;
  @override State<BrokerAuthShell> createState()=>_BrokerAuthShellState();
}
class _BrokerAuthShellState extends State<BrokerAuthShell> with WidgetsBindingObserver{
  final first=TextEditingController(),display=TextEditingController();
  bool arabic=false;
  String? error;
  int observed=-1;
  BrokerAccessRepository? access;
  OnboardingRepository? onboarding;
  @override void initState(){
    super.initState();WidgetsBinding.instance.addObserver(this);
    widget.identity.addListener(changed);widget.identity.start();
  }
  void changed(){
    if(!mounted)return;
    final i=widget.identity;
    if(observed!=i.generation){observed=i.generation;first.clear();display.clear();error=null;access=null;onboarding=null;}
    if(i.state==BrokerIdentityState.approved&&i.api!=null){access??=BrokerAccessRepository(i.api!);}else{access=null;}
    if(i.state==BrokerIdentityState.onboarding&&i.api!=null){
      final api=i.api!;
      onboarding??=OnboardingRepository(api,(path,body)=>api.post(path,body));
    }else{onboarding=null;}
    setState((){});
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed)widget.identity.refresh();
  }
  Future<void> run(Future<void> Function() action)async{
    setState(()=>error=null);
    final generation=widget.identity.generation;
    try{await action();}catch(_){if(mounted&&widget.identity.generation==generation)setState(()=>error='action_failed');}
  }
  @override void dispose(){
    WidgetsBinding.instance.removeObserver(this);widget.identity.removeListener(changed);
    widget.identity.dispose();first.dispose();display.dispose();super.dispose();
  }
  String tr(String en,String ar)=>arabic?ar:en;
  @override Widget build(BuildContext context){
    final i=widget.identity;
    if(i.state==BrokerIdentityState.approved&&access!=null){
      return DealBrokerApp(key:ValueKey(i.generation),repository:access!,profileRepository:access!,onSignOut:()=>run(i.signOut));
    }
    final generation=i.generation;
    final repository=onboarding;
    if(i.state==BrokerIdentityState.onboarding&&repository!=null){
      return MaterialApp(theme:shehnatTheme(arabic:arabic),locale:Locale(arabic?'ar':'en'),
        supportedLocales:const [Locale('en'),Locale('ar')],
        localizationsDelegates:const [GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,cupertino.GlobalCupertinoLocalizations.delegate],
        home:Scaffold(appBar:AppBar(title:const Text('SHEHNAT'),actions:[
          TextButton(onPressed:i.busy?null:()=>setState(()=>arabic=!arabic),child:Text(arabic?'English':'العربية')),
          TextButton(onPressed:i.busy?null:()=>run(i.signOut),child:Text(tr('Sign out','تسجيل الخروج'))),
        ]),body:BrokerOnboardingPage(key:ValueKey(generation),repository:repository,
          isCurrent:()=>mounted&&i.generation==generation&&i.state==BrokerIdentityState.onboarding&&identical(onboarding,repository),
          onRefreshAccess:()=>run(i.refresh))));
    }
    return MaterialApp(theme:shehnatTheme(arabic:arabic),locale:Locale(arabic?'ar':'en'),
      supportedLocales:const [Locale('en'),Locale('ar')],
      localizationsDelegates:const [GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,cupertino.GlobalCupertinoLocalizations.delegate],
      home:Scaffold(appBar:AppBar(title:const Text('SHEHNAT'),actions:[
        TextButton(onPressed:()=>setState(()=>arabic=!arabic),child:Text(arabic?'English':'العربية'))
      ]),body:LayoutBuilder(builder:(context,constraints){
        final wide=constraints.maxWidth>=840;
        final manifesto=BrokerHeroCard(
          padding:const EdgeInsets.all(28),
          child:Column(
            crossAxisAlignment:CrossAxisAlignment.start,
            mainAxisSize:MainAxisSize.min,
            children:[
              Container(
                padding:const EdgeInsets.symmetric(horizontal:10,vertical:4),
                decoration:BoxDecoration(
                  color:BrokerLedgerColors.goldOnBrand.withValues(alpha:0.16),
                  borderRadius:BorderRadius.circular(999),
                ),
                child:Text(tr('Deal Broker Trade Desk','مكتب تداول وسيط الصفقات'),
                  style:Theme.of(context).textTheme.labelSmall?.copyWith(color:BrokerLedgerColors.goldOnBrand)),
              ),
              const SizedBox(height:16),
              Text(tr('Finance physical export containers with full ledger clarity.','موّل حاويات التصدير الفعلية بوضوح محاسبي كامل.'),
                style:Theme.of(context).textTheme.headlineSmall?.copyWith(color:Colors.white,fontWeight:FontWeight.w700)),
              const SizedBox(height:12),
              Text(tr('Plan container shipments backed by verified Sales and Purchase Orders, fund your broker contribution from escrow-ready USD balances, and settle on real sale proceeds.','خطّط شحنات الحاويات المدعومة بأوامر البيع والشراء الموثّقة وموّل مساهمتك من رصيد الدولار الجاهز للضمان.'),
                style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:Colors.white.withValues(alpha:0.82))),
              const SizedBox(height:20),
              Divider(color:Colors.white.withValues(alpha:0.16)),
              const SizedBox(height:12),
              Text(tr('Transparent Trade Structure','هيكل تجاري شفاف'),
                style:Theme.of(context).textTheme.labelSmall?.copyWith(color:BrokerLedgerColors.goldOnBrand)),
              const SizedBox(height:4),
              Text(tr('Dedicated escrow per listing · Derived shipment stages · 1% fee on profitable settlements only.','حساب ضمان مخصص لكل صفقة · مراحل شحن مشتقة · رسوم 1% على الأرباح فقط.'),
                style:Theme.of(context).textTheme.bodySmall?.copyWith(color:Colors.white.withValues(alpha:0.78))),
            ],
          ),
        );
        final form=ShehnatPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          ShehnatDocHeader(title:tr('Deal Broker','وسيط الصفقات')),
          const SizedBox(height:ShehnatSpace.space2),
          if(i.state==BrokerIdentityState.signedOut)
            ShehnatButton(label:tr('Sign in with Google','تسجيل الدخول باستخدام Google'),loading:i.busy,onPressed:i.busy?null:()=>run(i.signIn)),
          if(i.state==BrokerIdentityState.registrationRequired)...[
            ShehnatTextField(label:tr('First name','الاسم الأول'),controller:first,enabled:!i.busy),
            ShehnatTextField(label:tr('Display name','اسم العرض'),controller:display,enabled:!i.busy),
            const SizedBox(height:ShehnatSpace.space2),
            ShehnatButton(label:tr('Create account','إنشاء الحساب'),loading:i.busy,onPressed:i.busy?null:()=>run(()=>i.register(first.text,display.text))),
          ],
          if(i.state==BrokerIdentityState.onboarding)
            ShehnatCallout(message:tr('Deal Broker registration requires KYC and independent role approval. Refresh access to load the onboarding workspace.','يتطلب تسجيل وسيط الصفقات التحقق من الهوية والموافقة المستقلة. نماذج التسجيل قيد الربط.')),
          if(i.state==BrokerIdentityState.locked)
            ShehnatCallout(message:tr('Access is locked while account eligibility is checked or unavailable.','الوصول مقفل أثناء التحقق من أهلية الحساب أو عند تعذرها.')),
          if(i.state!=BrokerIdentityState.signedOut)...[
            const SizedBox(height:ShehnatSpace.space1),
            ShehnatButton(label:tr('Refresh access','تحديث الوصول'),variant:ShehnatButtonVariant.secondary,onPressed:i.busy?null:()=>run(i.refresh)),
            const SizedBox(height:ShehnatSpace.space1),
            ShehnatButton(label:tr('Sign out','تسجيل الخروج'),variant:ShehnatButtonVariant.secondary,onPressed:i.busy?null:()=>run(i.signOut)),
          ],
          if(error!=null)...[
            const SizedBox(height:ShehnatSpace.space1),
            ShehnatCallout(message:tr('Action could not be confirmed. Refresh before retrying.','تعذر تأكيد الإجراء. حدّث الحالة قبل إعادة المحاولة.')),
          ],
        ]));
        return Center(child:SingleChildScrollView(
          padding:const EdgeInsets.all(ShehnatSpace.space3),
          child:ConstrainedBox(
            constraints:BoxConstraints(maxWidth:wide?920:480),
            child:wide
              ?Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
                  Expanded(flex:5,child:manifesto),
                  const SizedBox(width:24),
                  Expanded(flex:5,child:form),
                ])
              :Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  manifesto,
                  const SizedBox(height:16),
                  form,
                ]),
          ),
        ));
      })));
  }
}
