import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

final _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);
final _hash = RegExp(r'^[0-9a-f]{64}$');

final class LegalConsentReceipt {
  const LegalConsentReceipt(
    this.id,
    this.documentId,
    this.code,
    this.locale,
    this.revision,
    this.contentHash,
    this.acceptedAt,
  );
  final String id, documentId, code, locale, contentHash;
  final int revision;
  final DateTime acceptedAt;

  factory LegalConsentReceipt.fromJson(Map<String, dynamic> json) {
    final id = json['id'],
        documentId = json['legalDocumentId'],
        code = json['code'],
        locale = json['locale'],
        revision = json['revision'],
        hash = json['contentHash'],
        acceptedAt = json['acceptedAt'];
    final date = acceptedAt is String ? DateTime.tryParse(acceptedAt) : null;
    if (id is! String ||
        !_uuid.hasMatch(id) ||
        documentId is! String ||
        !_uuid.hasMatch(documentId) ||
        code is! String ||
        code.trim().isEmpty ||
        locale is! String ||
        locale.trim().isEmpty ||
        revision is! int ||
        revision < 1 ||
        hash is! String ||
        !_hash.hasMatch(hash) ||
        date == null ||
        !date.isUtc) {
      throw const FormatException('Invalid consent receipt');
    }
    return LegalConsentReceipt(
      id.toLowerCase(),
      documentId,
      code,
      locale,
      revision,
      hash,
      date,
    );
  }
}

final class LegalConsentHistory {
  const LegalConsentHistory(this.items, this.nextBefore);
  final List<LegalConsentReceipt> items;
  final String? nextBefore;

  factory LegalConsentHistory.fromJson(
    Map<String, dynamic> json, {
    String? before,
  }) {
    final raw = json['items'], cursor = json['nextBefore'];
    if (raw is! List ||
        raw.length > 50 ||
        !json.containsKey('nextBefore') ||
        (cursor != null && (cursor is! String || !_uuid.hasMatch(cursor)))) {
      throw const FormatException('Invalid consent page');
    }
    final rows = raw
        .map(
          (item) => LegalConsentReceipt.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    String? previous = before;
    for (final row in rows) {
      if (previous != null && row.id.compareTo(previous.toLowerCase()) >= 0) {
        throw const FormatException('Invalid consent order');
      }
      previous = row.id;
    }
    if (cursor != null &&
        (rows.length != 50 ||
            rows.last.id != cursor.toString().toLowerCase())) {
      throw const FormatException('Invalid consent cursor');
    }
    return LegalConsentHistory(
      List.unmodifiable(rows),
      cursor?.toString().toLowerCase(),
    );
  }

  static Future<LegalConsentHistory> load(InvestorApi api) async =>
      LegalConsentHistory.fromJson(await api.legalConsentHistory());

  Future<LegalConsentHistory> more(InvestorApi api) async {
    final cursor = nextBefore;
    if (cursor == null) return this;
    final page = LegalConsentHistory.fromJson(
      await api.legalConsentHistory(before: cursor),
      before: cursor,
    );
    return LegalConsentHistory(
      List.unmodifiable([...items, ...page.items]),
      page.nextBefore,
    );
  }
}

/// Historical receipts are immutable metadata, not copies of retired legal text.
class LegalConsentHistoryView extends StatelessWidget {
  const LegalConsentHistoryView({super.key, required this.api});
  final InvestorApi api;
  @override
  Widget build(
    BuildContext context,
  ) => BlocProvider<ReadBloc<LegalConsentHistory>>(
    create: (_) => ReadBloc<LegalConsentHistory>(
      () => LegalConsentHistory.load(api),
      loadMore: (history) => history.more(api),
    )..add(const ReadRequested()),
    child:
        BlocBuilder<
          ReadBloc<LegalConsentHistory>,
          ReadState<LegalConsentHistory>
        >(
          builder: (context, state) {
            final copy = InvestorStrings.of(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShehnatSectionHeader(title: copy.consentHistoryTitle),
                switch (state) {
                  ReadLoading<LegalConsentHistory>() => const InvestorLoading(),
                  ReadFailed<LegalConsentHistory>() => InvestorNotice(
                    message: copy.consentHistoryFailed,
                  ),
                  ReadReady<LegalConsentHistory>(
                    :final value,
                    :final loadingMore,
                    :final pageError,
                  ) =>
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (value.items.isEmpty) Text(copy.consentHistoryEmpty),
                        for (final receipt in value.items)
                          ShehnatPanel(
                            child: Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                title: Text(
                                  copy.consentReceiptTitle(
                                    receipt.code,
                                    '${receipt.revision}',
                                  ),
                                ),
                                subtitle: Text(
                                  copy.consentAccepted(
                                    formatInstant(context, receipt.acceptedAt),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (pageError != null)
                          InvestorNotice(
                            message: copy.consentHistoryMoreFailed,
                          ),
                        if (loadingMore)
                          const InvestorLoading(more: true, showLabel: false),
                        if (value.nextBefore != null)
                          TextButton(
                            onPressed: loadingMore
                                ? null
                                : () => context
                                      .read<ReadBloc<LegalConsentHistory>>()
                                      .add(const ReadMoreRequested()),
                            child: Text(copy.consentHistoryLoadMore),
                          ),
                      ],
                    ),
                },
                TextButton(
                  onPressed: () => context
                      .read<ReadBloc<LegalConsentHistory>>()
                      .add(const ReadRequested()),
                  child: Text(copy.consentHistoryRefresh),
                ),
              ],
            );
          },
        ),
  );
}
