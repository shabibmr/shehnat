import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import '../data/document_inventory.dart';

class DocumentInventoryPage extends StatelessWidget {
  const DocumentInventoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final api=context.watch<InvestorApi>();
    final auth=context.read<AuthBloc>();
    final session=context.watch<AuthBloc>().state;
    if(session is! AuthAuthenticated||!auth.isCurrentSession(session.account)) {
      return ScaffoldPage(screenId:'PROF-DOCS',illustration:ShehnatArt.documents,title:InvestorStrings().myDocuments2,purpose:'Sign in to continue.');
    }
    return BlocProvider<ReadBloc<DocumentInventory>>(
      key:ObjectKey(api),
      create:(_)=>ReadBloc<DocumentInventory>(()=>DocumentInventory.load(api,
        current:()=>auth.isCurrentSession(session.account)))..add(const ReadRequested()),
      child:const _InventoryView(),
    );
  }
}

class _InventoryView extends StatefulWidget {
  const _InventoryView();
  @override
  State<_InventoryView> createState()=>_InventoryViewState();
}
class _InventoryViewState extends State<_InventoryView> {
  String? category;
  @override
  Widget build(BuildContext context)=>BlocBuilder<ReadBloc<DocumentInventory>,ReadState<DocumentInventory>>(
    builder:(context,state)=>ScaffoldPage(
      screenId:'PROF-DOCS',illustration:ShehnatArt.documents,title:InvestorStrings().myDocuments2,
      purpose:'Recorded documents belonging to your account. File retrieval and verification evidence are not provided by this inventory.',
      children:[
        ScreenButton(label:InvestorStrings().refreshDocuments,onPressed:state is ReadLoading<DocumentInventory>?null:(){
          setState(()=>category=null);
          context.read<ReadBloc<DocumentInventory>>().add(const ReadRequested());
        }),
        switch(state){
          ReadLoading<DocumentInventory>()=>const LinearProgressIndicator(),
          ReadFailed<DocumentInventory>()=>ShehnatCallout(message:InvestorStrings().unableToLoadDocumentsRefresh,tone:ShehnatCalloutTone.error),
          ReadReady<DocumentInventory>(:final value)=>Column(
            crossAxisAlignment:CrossAxisAlignment.stretch,
            children:[
              if(value.mayBeTruncated)Text(InvestorStrings().showingUpToRecordedDocuments),
              DropdownButton<String>(
                isExpanded:true,
                value:value.categories.contains(category)?category:'',
                items:[DropdownMenuItem(value:'',child:Text(InvestorStrings().allCategories)),
                  for(final code in value.categories)DropdownMenuItem(value:code,child:Text(code.replaceAll('_',' ')))],
                onChanged:(selection)=>setState(()=>category=selection==''?null:selection),
              ),
              if(value.matching(value.categories.contains(category)?category:null).isEmpty)
                ShehnatEmptyState(title:InvestorStrings().noMatchingRecordedDocuments,illustration:ShehnatArt.documents),
              for(final item in value.matching(value.categories.contains(category)?category:null))
                ExpansionTile(key:ValueKey(item.id),title:Text(item.documentType.replaceAll('_',' ')),
                  subtitle:Text(InvestorStrings().recordedStatus(item.status)),
                  children:[ShehnatFact(InvestorStrings().created(item.createdAt),separator: ': '),SelectableText(InvestorStrings().documentReference(item.id))]),
            ],
          ),
        },
      ],
    ),
  );
}
