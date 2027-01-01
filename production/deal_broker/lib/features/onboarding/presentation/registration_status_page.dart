import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../data/onboarding_repository.dart';
import '../domain/registration.dart';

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
      final items=s.data!;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        const ShehnatDocHeader(title:'Registration status',eyebrow:'DEAL BROKER'),
        const SizedBox(height:ShehnatSpace.space2),
        if(items.isEmpty)ShehnatEmptyState(title:'No registration applications yet',action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.applications()))),
        for(final a in items)...[
          ShehnatPanel(
            title:a.type.replaceAll('_',' '),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[
                BrokerStatusPill(status:a.status),
                const Spacer(),
                Text('v${a.version}',style:Theme.of(context).textTheme.labelSmall?.copyWith(color:ShehnatTokens.of(context).inkMuted,fontFeatures:const [FontFeature.tabularFigures()])),
              ]),
              const SizedBox(height:ShehnatSpace.space1),
              BrokerKvRow(label:'Status',value:a.status),
              BrokerKvRow(label:'Version',value:'v${a.version}',showDivider:a.reason!=null),
              if(a.reason!=null)BrokerKvRow(label:'Decision reason',value:a.reason!,showDivider:false),
              if(a.finalRejection)...[
                const SizedBox(height:ShehnatSpace.space1),
                const ShehnatCallout(message:'Only the owner can reopen a rejected application.'),
              ],
            ]),
          ),
          const SizedBox(height:ShehnatSpace.space2),
        ],
      ]);
    }));
}
