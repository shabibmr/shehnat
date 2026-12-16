import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'legal_documents.dart';
import 'legal_consent_history.dart';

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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _LegalContent(),
        LegalConsentHistoryView(key:ObjectKey(api),api:api),
      ]),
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
        ShehnatHeading(InvestorStrings.of(context).legalDocuments),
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
                  ExpansionTile(
                    title: Text(doc.title),
                    subtitle: Text(InvestorStrings.of(context).revision3('${doc.revision}', doc.accepted ? "Accepted" : "Not yet accepted")),
                    children: [Padding(padding: const EdgeInsets.all(12), child: SelectableText(doc.body))],
                  ),
                Text(value.accepted ? 'Current versions accepted on the server.' :
                  'Acceptance is recorded only when your complete identity verification application is submitted.'),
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
