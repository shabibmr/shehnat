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
    if(session is! AuthAuthenticated)return ScaffoldPage(illustration:ShehnatArt.notification,screenId:'PROF-NOTIF',title:InvestorStrings.of(context).notifications,purpose:InvestorStrings.of(context).signInToContinue);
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
      return ScaffoldPage(illustration:ShehnatArt.notification,screenId:'PROF-NOTIF',title:InvestorStrings.of(context).notifications,
        purpose:InvestorStrings.of(context).yourDeliveredInAppAccount,
        children:[
          Semantics(liveRegion:true,child:Text(state.unreadCount==null?InvestorStrings.of(context).unreadCountUnavailable:InvestorStrings.of(context).unread(state.unreadCount!))),
          SwitchListTile(title:Text(InvestorStrings.of(context).unreadOnly),value:state.unreadOnly,
            onChanged:state.busy?null:(value)=>cubit.refresh(unread:value)),
          ScreenButton(label:InvestorStrings.of(context).refreshNotifications,onPressed:state.busy?null:()=>cubit.refresh()),
          if(state.loading||state.busy)const InvestorLoading(showLabel:false),
          if(state.error!=null)InvestorNotice(message:state.error!,tone:ShehnatCalloutTone.error),
          if(!state.loading&&state.error==null&&state.items.isEmpty)
            ShehnatEmptyState(title:state.unreadOnly?InvestorStrings.of(context).noUnreadNotifications:InvestorStrings.of(context).noNotifications,illustration:ShehnatArt.notification),
          for(final item in state.items)
            Padding(key:ValueKey(item.id),padding:const EdgeInsets.only(bottom:12),child:ShehnatPanel(
              title:item.label,
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                ShehnatFact(InvestorStrings.of(context).delivered(item.deliveredAt),separator: ': '),
                Text(item.readAt==null?InvestorStrings.of(context).unreadLabel:InvestorStrings.of(context).read),
                if(item.readAt==null)TextButton(onPressed:state.busy?null:()=>cubit.markRead(item.id),child:Text(InvestorStrings.of(context).markAsRead)),
              ]),
            )),
          if(state.cursor!=null)ScreenButton(label:InvestorStrings.of(context).loadOlderNotifications,onPressed:state.busy?null:cubit.more),
          ShehnatCallout(message:InvestorStrings.of(context).theTitleIsTheStored),
        ]);
    },
  );
}
