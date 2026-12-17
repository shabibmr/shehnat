import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../data/onboarding_repository.dart';
import '../domain/broker_registration.dart';
import '../domain/registration.dart';
import 'registration_tracking_panel.dart';

class RegistrationStatusPage extends StatefulWidget{
  const RegistrationStatusPage({super.key,required this.repository});
  final OnboardingRepository repository;
  @override State<RegistrationStatusPage> createState()=>_RegistrationStatusPageState();
}
class _RegistrationStatusPageState extends State<RegistrationStatusPage>{
  late Future<List<RegistrationApplication>> data;
  @override void initState(){super.initState();data=widget.repository.applications();}
  @override void didUpdateWidget(covariant RegistrationStatusPage old){super.didUpdateWidget(old);if(!identical(old.repository,widget.repository))data=widget.repository.applications();}
  @override Widget build(BuildContext context)=>Scaffold(body:FutureBuilder<List<RegistrationApplication>>(
    key:ObjectKey(widget.repository),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Registration unavailable',action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.applications()))));
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Registration status'),
        RegistrationTrackingPanel(tracking:RegistrationTracking.of(
          s.data!.where((a)=>a.type=='manager_registration'&&a.status!='withdrawn').firstOrNull,null)),
        for(final a in s.data!)ShehnatPanel(title:a.type.replaceAll('_',' '),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(a.status),if(a.reason!=null)Text(a.reason!),
          if(a.finalRejection)const ShehnatCallout(message:'Only the owner can reopen a rejected application.'),
        ])),
      ]);
    }));
}
