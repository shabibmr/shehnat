import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import '../data/bank_history.dart';

class BankHistoryPanel extends StatefulWidget {
  const BankHistoryPanel({super.key, required this.api, required this.current});
  final InvestorApi api;
  final bool Function() current;
  @override
  State<BankHistoryPanel> createState() => _BankHistoryPanelState();
}

class _BankHistoryPanelState extends State<BankHistoryPanel> {
  bool _open = false;
  Future<BankHistoryPage> _read({String? before}) async {
    if (!widget.current()) throw const SessionRevoked();
    final api = widget.api;
    final page = BankHistoryPage.fromJson(
      await api.bankHistory(before: before),
    );
    if (!mounted || !widget.current() || !identical(api, widget.api)) {
      throw const SessionRevoked();
    }
    return page;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.current()) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenButton(
          label: _open
              ? InvestorStrings.of(context).closeAccountHistory
              : InvestorStrings.of(context).viewFullAccountHistory,
          variant: ShehnatButtonVariant.secondary,
          onPressed: () => setState(() => _open = !_open),
        ),
        if (_open)
          BlocProvider<ReadBloc<BankHistoryPage>>(
            key: ObjectKey(widget.api),
            create: (_) => ReadBloc<BankHistoryPage>(
              () => _read(),
              loadMore: (page) async => page.nextCursor == null
                  ? page
                  : page.append(await _read(before: page.nextCursor)),
            )..add(const ReadRequested()),
            child:
                BlocBuilder<
                  ReadBloc<BankHistoryPage>,
                  ReadState<BankHistoryPage>
                >(
                  builder: (context, state) {
                    if (!widget.current()) return const SizedBox.shrink();
                    final bloc = context.read<ReadBloc<BankHistoryPage>>();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatSectionHeader(
                          title: InvestorStrings.of(context)
                              .infoBankReviewHistory,
                        ),
                        if (state is ReadLoading<BankHistoryPage>)
                          const InvestorLoading(showLabel: false),
                        if (state is ReadFailed<BankHistoryPage>)
                          InvestorNotice(
                            message: InvestorStrings.of(context)
                                .unableToLoadAccountHistory,
                          ),
                        if (state is ReadReady<BankHistoryPage>) ...[
                          if (state.value.items.isEmpty)
                            Text(
                              InvestorStrings.of(context)
                                  .noRecordedAccountHistory,
                            ),
                          for (final row in state.value.items)
                            InvestorCompactPanel(
                              title: row.event.label,
                              child: ShehnatMetricGroup(
                                minimumCellWidth: 136,
                                maxColumns: 2,
                                items: [
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(context).bankName,
                                    row.currentBankName,
                                  ),
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(context)
                                        .infoAccountSuffix,
                                    row.currentLastFour ??
                                        InvestorStrings.of(context)
                                            .suffixUnavailable,
                                  ),
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(context)
                                        .infoBankAccountState,
                                    row.currentlyActive
                                        ? InvestorStrings.of(context)
                                              .activeAccount
                                        : InvestorStrings.of(context)
                                              .inactiveAccount,
                                  ),
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(context)
                                        .infoEquityRecordedAt,
                                    formatInstantText(
                                      context,
                                      row.event.recordedAt,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (state.pageError != null)
                            InvestorNotice(
                              message: InvestorStrings.of(context)
                                  .unableToLoadOlderEvents,
                            ),
                          if (state.value.nextCursor != null)
                            ScreenButton(
                              label: InvestorStrings.of(context)
                                  .loadOlderAccountEvents,
                              variant: ShehnatButtonVariant.secondary,
                              onPressed: state.loadingMore
                                  ? null
                                  : () => bloc.add(const ReadMoreRequested()),
                            ),
                        ],
                        ScreenButton(
                          label: InvestorStrings.of(context)
                              .refreshAccountHistory,
                          variant: ShehnatButtonVariant.secondary,
                          onPressed: () => bloc.add(const ReadRequested()),
                        ),
                      ],
                    );
                  },
                ),
          ),
      ],
    );
  }
}
