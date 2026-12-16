import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import '../data/document_inventory.dart';
import 'package:shehnat_investor/registration/legal_consent_history.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

class DocumentInventoryPage extends StatelessWidget {
  const DocumentInventoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final api=context.watch<InvestorApi>();
    final auth=context.read<AuthBloc>();
    final session=context.watch<AuthBloc>().state;
    if(session is! AuthAuthenticated||!auth.isCurrentSession(session.account)) {
      return ScaffoldPage(screenId:'PROF-DOCS',illustration:ShehnatArt.documents,title:InvestorStrings().myDocuments2,purpose:InvestorStrings.of(context).signInToContinue);
    }
    return BlocProvider<ReadBloc<DocumentInventory>>(
      key:ObjectKey(api),
      create:(_)=>ReadBloc<DocumentInventory>(()=>DocumentInventory.load(api,
        current:()=>auth.isCurrentSession(session.account)))..add(const ReadRequested()),
      child:_InventoryView(api:api,isCurrent:()=>auth.isCurrentSession(session.account)),
    );
  }
}

class _InventoryView extends StatefulWidget {
  const _InventoryView({required this.api,required this.isCurrent});
  final InvestorApi api;
  final bool Function() isCurrent;
  @override
  State<_InventoryView> createState()=>_InventoryViewState();
}
class _InventoryViewState extends State<_InventoryView> {
  String? category;
  bool _showConsents=false;
  @override
  Widget build(BuildContext context)=>BlocBuilder<ReadBloc<DocumentInventory>,ReadState<DocumentInventory>>(
    builder:(context,state)=>!widget.isCurrent()?const SizedBox.shrink():ScaffoldPage(
      screenId:'PROF-DOCS',illustration:ShehnatArt.documents,layout:InvestorPageLayout.detail,title:InvestorStrings().myDocuments2,
      purpose:InvestorStrings.of(context).kycDocumentInventoryScope,
      children:[
        Text(InvestorStrings.of(context).kycDocumentInventoryHint),
        ScreenButton(label:InvestorStrings().refreshDocuments,onPressed:state is ReadLoading<DocumentInventory>?null:(){
          setState(()=>category=null);
          context.read<ReadBloc<DocumentInventory>>().add(const ReadRequested());
        }),
        switch(state){
          ReadLoading<DocumentInventory>()=>const InvestorLoading(),
          ReadFailed<DocumentInventory>()=>ShehnatCallout(message:InvestorStrings().unableToLoadDocumentsRefresh,tone:ShehnatCalloutTone.error),
          ReadReady<DocumentInventory>(:final value)=>Column(
            crossAxisAlignment:CrossAxisAlignment.stretch,
            children:[
              if(value.mayBeTruncated)Text(InvestorStrings().showingUpToRecordedDocuments),
              ShehnatSectionHeader(title:InvestorStrings.of(context).kycFilterDocuments),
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
                Padding(key:ValueKey(item.id),padding:const EdgeInsets.only(bottom:ShehnatSpace.space1),
                  child:ShehnatPanel(child:Material(type:MaterialType.transparency,child:ExpansionTile(
                    title:Text(item.documentType.replaceAll('_',' ')),
                    subtitle:Text(InvestorStrings().recordedStatus(item.status)),
                    children:[
                      ShehnatMetricGroup(maxColumns:1,items:[
                        ShehnatDisplayValue(InvestorStrings.of(context).infoDocumentCreatedAt,item.createdAt),
                      ]),
                      SelectableText(InvestorStrings().documentReference(item.id)),
                    ])))),
            ],
          ),
        },
        TextButton(onPressed:()=>setState(()=>_showConsents=!_showConsents),
          child:Text(_showConsents?InvestorStrings.of(context).kycHideRecordedConsents:InvestorStrings.of(context).kycViewRecordedConsents)),
        if(_showConsents&&widget.isCurrent())...[
          Text(InvestorStrings.of(context).kycConsentHistoryNotice),
          LegalConsentHistoryView(key:ObjectKey(widget.api),api:widget.api),
        ],
      ],
    ),
  );
}
