import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../app.dart';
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
      ]),body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),
        child:ListView(shrinkWrap:true,padding:const EdgeInsets.all(ShehnatSpace.space3),children:[
          ShehnatDocHeader(title:tr('Deal Broker','وسيط الصفقات')),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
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
              ShehnatButton(label:tr('Refresh access','تحديث الوصول'),variant:ShehnatButtonVariant.secondary,onPressed:i.busy?null:()=>run(i.refresh)),
              ShehnatButton(label:tr('Sign out','تسجيل الخروج'),variant:ShehnatButtonVariant.secondary,onPressed:i.busy?null:()=>run(i.signOut)),
            ],
            if(error!=null)ShehnatCallout(message:tr('Action could not be confirmed. Refresh before retrying.','تعذر تأكيد الإجراء. حدّث الحالة قبل إعادة المحاولة.')),
          ])),
        ])))));
  }
}
