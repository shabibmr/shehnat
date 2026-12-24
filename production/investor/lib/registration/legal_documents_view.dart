import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'legal_documents.dart';

/// Read-only preview; acceptance is persisted exclusively by KYC submission.
class LegalDocumentsView extends StatelessWidget {
  const LegalDocumentsView({super.key});
  @override
  Widget build(BuildContext context) {
    final api = context.watch<InvestorApi>();
    return BlocProvider<ReadBloc<LegalDocuments>>(
      key: ObjectKey(api),
      create: (_) => ReadBloc<LegalDocuments>(() async =>
          LegalDocuments.fromJson(await api.legalDocuments()))..add(const ReadRequested()),
      child: const _LegalContent(),
    );
  }
}

class _LegalContent extends StatelessWidget {
  const _LegalContent();
  @override
  Widget build(BuildContext context) => BlocBuilder<ReadBloc<LegalDocuments>, ReadState<LegalDocuments>>(
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatSectionHeader(title: InvestorStrings.of(context).legalDocuments),
        const SizedBox(height: 8),
        switch (state) {
          ReadLoading<LegalDocuments>() => const InvestorLoading(),
          ReadFailed<LegalDocuments>() => InvestorNotice(message: InvestorStrings.of(context).unableToLoadCurrentLegal),
          ReadReady<LegalDocuments>(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!value.ready) Text(InvestorStrings.of(context).requiredLegalDocumentsAreUnavailable)
              else ...[
                for (final doc in value.items)
                  ShehnatPanel(child: Material(type: MaterialType.transparency, child: ExpansionTile(
                    // Without its own key it reads the page's saved scroll offset.
                    key: PageStorageKey('legal-${doc.id}'),
                    title: Text(doc.title),
                    subtitle: Text(InvestorStrings.of(context).revisionWithStatus('${doc.revision}', doc.accepted ? InvestorStrings.of(context).infoAccepted : InvestorStrings.of(context).infoNotYetAccepted)),
                    children: [Padding(padding: const EdgeInsets.all(12), child: SelectableText(doc.body, key: PageStorageKey('legal-text-${doc.id}')))],
                  ))),
                Text(value.accepted ? InvestorStrings.of(context).currentVersionsAcceptedOnThe :
                  InvestorStrings.of(context).acceptanceIsRecordedOnlyWhen),
              ],
            ],
          ),
        },
        TextButton(onPressed: () => context.read<ReadBloc<LegalDocuments>>().add(const ReadRequested()),
          child: Text(InvestorStrings.of(context).refreshLegalDocuments)),
      ],
    ),
  );
}
