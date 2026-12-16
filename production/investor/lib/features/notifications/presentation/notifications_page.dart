import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocProvider,BlocBuilder,ReadContext,WatchContext;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'inbox_cubit.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context){
    final api=context.watch<InvestorApi>();
    final auth=context.read<AuthBloc>();
    final session=auth.state;
    if(session is! AuthAuthenticated)return const ScaffoldPage(screenId:'PROF-NOTIF',title:'Notifications',purpose:'Sign in to continue.');
    return BlocProvider<InboxCubit>(
      key:ObjectKey(api),
      create:(_)=>InboxCubit(api,current:()=>auth.isCurrentSession(session.account))..refresh(),
      child:const _InboxView(),
    );
  }
}

class _InboxView extends StatelessWidget {
  const _InboxView();
  @override
  Widget build(BuildContext context)=>BlocBuilder<InboxCubit,InboxState>(
    builder:(context,state){
      final cubit=context.read<InboxCubit>();
      return ScaffoldPage(screenId:'PROF-NOTIF',title:'Notifications',
        purpose:'Your delivered in-app account notices.',
        children:[
          Semantics(liveRegion:true,child:Text(InvestorStrings.of(context).unread(state.unreadCount))),
          SwitchListTile(title:Text(InvestorStrings.of(context).unreadOnly),value:state.unreadOnly,
            onChanged:state.busy?null:(value)=>cubit.refresh(unread:value)),
          ScreenButton(label:'Refresh notifications',onPressed:state.busy?null:()=>cubit.refresh()),
          if(state.loading||state.busy)const InvestorLoading(showLabel:false),
          if(state.error!=null)InvestorNotice(message:state.error!),
          if(!state.loading&&state.error==null&&state.items.isEmpty)
            ShehnatEmptyState(title:state.unreadOnly?'No unread notifications':'No notifications'),
          for(final item in state.items)
            Padding(key:ValueKey(item.id),padding:const EdgeInsets.only(bottom:12),child:ShehnatPanel(
              title:item.label,
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(InvestorStrings.of(context).delivered(item.deliveredAt)),
                Text(item.readAt==null?'Unread':'Read'),
                if(item.readAt==null)TextButton(onPressed:state.busy?null:()=>cubit.markRead(item.id),child:Text(InvestorStrings.of(context).markAsRead)),
              ]),
            )),
          if(state.cursor!=null)ScreenButton(label:'Load older notifications',onPressed:state.busy?null:cubit.more),
          const ShehnatCallout(message:'The title is the stored event. Amounts, bank details and reasons are not included. This screen does not confirm an external payment. Push and email are not available.'),
        ]);
    },
  );
}
