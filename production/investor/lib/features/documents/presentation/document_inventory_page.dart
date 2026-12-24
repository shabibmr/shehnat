import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/registration/legal_consent_history.dart';
import 'package:shehnat_investor/registration/legal_documents_view.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import '../data/document_inventory.dart';

class DocumentInventoryPage extends StatelessWidget {
  const DocumentInventoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    final state = auth.state;
    final copy = InvestorStrings.of(context);
    if (state is! AuthAuthenticated || !auth.isCurrentSession(state.account)) {
      return ScaffoldPage(
        screenId: 'PROF-DOCS',
        title: copy.myDocuments2,
        purpose: copy.signInToContinue,
      );
    }
    final api = context.watch<InvestorApi>();
    bool current() => auth.isCurrentSession(state.account);
    return BlocProvider(
      key: ValueKey((api, state.account.accountId)),
      create: (_) => ReadBloc<DocumentInventory>(
        () => DocumentInventory.load(api, current: current),
      )..add(const ReadRequested()),
      child: _DocumentRecords(api: api, current: current),
    );
  }
}

class _DocumentRecords extends StatefulWidget {
  const _DocumentRecords({required this.api, required this.current});
  final InvestorApi api;
  final bool Function() current;
  @override
  State<_DocumentRecords> createState() => _DocumentRecordsState();
}

class _DocumentRecordsState extends State<_DocumentRecords> {
  String? _category;
  bool _receipts = false;
  bool _legal = false;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final state = context.watch<ReadBloc<DocumentInventory>>().state;
    if (!widget.current()) return const SizedBox.shrink();
    return ScaffoldPage(
      screenId: 'PROF-DOCS',
      layout: InvestorPageLayout.detail,
      illustration: ShehnatArt.documents,
      title: copy.myDocuments2,
      purpose: copy.kycDocumentInventoryScope,
      children: [
        ShehnatSectionHeader(title: copy.uploadedDocuments),
        Text(copy.uploadedDocumentsScope),
        const SizedBox(height: ShehnatSpace.space2),
        ScreenButton(
          label: copy.refreshDocuments,
          variant: ShehnatButtonVariant.secondary,
          onPressed: state is ReadLoading<DocumentInventory>
              ? null
              : () {
                  setState(() => _category = null);
                  context.read<ReadBloc<DocumentInventory>>().add(
                    const ReadRequested(),
                  );
                },
        ),
        if (state is ReadLoading<DocumentInventory>) const InvestorLoading(),
        if (state is ReadFailed<DocumentInventory>)
          ShehnatCallout(
            message: copy.unableToLoadDocumentsRefresh,
            tone: ShehnatCalloutTone.error,
          ),
        if (state is ReadReady<DocumentInventory>) ...[
          if (state.value.mayBeTruncated)
            Text(copy.showingUpToRecordedDocuments),
          ShehnatSectionHeader(title: copy.kycFilterDocuments),
          DropdownButton<String>(
            isExpanded: true,
            value: state.value.categories.contains(_category) ? _category : '',
            items: [
              DropdownMenuItem(value: '', child: Text(copy.allCategories)),
              for (final category in state.value.categories)
                DropdownMenuItem(
                  value: category,
                  child: Text(copy.recordLabel(category)),
                ),
            ],
            onChanged: (value) =>
                setState(() => _category = value == '' ? null : value),
          ),
          const SizedBox(height: ShehnatSpace.space2),
          if (state.value
              .matching(
                state.value.categories.contains(_category) ? _category : null,
              )
              .isEmpty)
            ShehnatEmptyState(
              title: copy.noMatchingRecordedDocuments,
              illustration: ShehnatArt.documents,
            ),
          for (final item in state.value.matching(
            state.value.categories.contains(_category) ? _category : null,
          ))
            Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: ShehnatSpace.space1),
              child: InvestorCompactPanel(
                title: copy.recordLabel(item.documentType),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(copy.recordedStatus(item.status)),
                    ShehnatMetricGroup(
                      maxColumns: 1,
                      items: [
                        ShehnatDisplayValue(
                          copy.infoDocumentCreatedAt,
                          formatInstantText(context, item.createdAt),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: ShehnatSpace.space2),
        InvestorCompactPanel(
          title: copy.receiptsAndStatements,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (label, route) in [
                (copy.openWalletStatement, '/wallet'),
                (copy.openInvestmentReceipts, '/portfolio'),
                (copy.openSettlementStatement, '/portfolio?statement=posted'),
              ])
                ScreenButton(
                  label: label,
                  variant: ShehnatButtonVariant.secondary,
                  onPressed: () => context.go(route),
                ),
            ],
          ),
        ),
        const SizedBox(height: ShehnatSpace.space2),
        InvestorCompactPanel(
          title: copy.legalAndAgreements,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ScreenButton(
                label: _legal
                    ? copy.hideTermsAndPrivacy
                    : copy.viewTermsAndPrivacy,
                variant: ShehnatButtonVariant.secondary,
                onPressed: () => setState(() => _legal = !_legal),
              ),
              if (_legal && widget.current())
                const LegalDocumentsView(),
              ScreenButton(
                label: _receipts
                    ? copy.kycHideRecordedConsents
                    : copy.kycViewRecordedConsents,
                variant: ShehnatButtonVariant.secondary,
                onPressed: () => setState(() => _receipts = !_receipts),
              ),
              if (_receipts && widget.current()) ...[
                Material(
                  type: MaterialType.transparency,
                  child: LegalConsentHistoryView(
                    key: ObjectKey(widget.api),
                    api: widget.api,
                  ),
                ),
              ],
              const SizedBox(height: ShehnatSpace.space1),
              Text(
                copy.investmentAgreements,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(copy.investmentAgreementsMissing),
            ],
          ),
        ),
      ],
    );
  }
}
