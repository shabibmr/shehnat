import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocProvider, BlocBuilder, BlocListener, ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import '../data/withdrawal_data.dart';
import 'withdrawal_cubit.dart';

class WithdrawPage extends StatelessWidget {
  const WithdrawPage({super.key});
  @override
  Widget build(BuildContext context) {
    final api = context.watch<InvestorApi>();
    final auth = context.read<AuthBloc>();
    final access = context.read<AccessBloc>();
    final session = auth.state;
    if (session is! AuthAuthenticated) {
      return JourneyPage(
        id: 'WAL-05',
        title: InvestorStrings.of(context).withdraw,
        child: Text(InvestorStrings.of(context).signInToContinue),
      );
    }
    return BlocProvider<WithdrawalCubit>(
      key: ObjectKey(api),
      create: (_) => WithdrawalCubit(
        api,
        session.account.accountId,
        context.read<WithdrawalStore?>() ?? const SecureWithdrawalStore(),
        current: () => auth.isCurrentSession(session.account),
        canDispatch: () =>
            !access.isClosed && access.state.canOpenWalletCommands,
      )..load(),
      child: const _WithdrawalForm(),
    );
  }
}

class _WithdrawalForm extends StatefulWidget {
  const _WithdrawalForm();
  @override
  State<_WithdrawalForm> createState() => _WithdrawalFormState();
}

class _WithdrawalFormState extends State<_WithdrawalForm> {
  final _amount = TextEditingController();
  VerifiedBank? _bank;
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _review(
    WithdrawalCubit cubit,
    WithdrawalData data,
    VerifiedBank bank,
  ) async {
    final input = _amount.text;
    String cents;
    try {
      cents = validatedWithdrawalAmount(input, data);
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(InvestorStrings.of(context).enterAValidUsdAmount),
        ),
      );
      return;
    }
    final approved = await showShehnatConfirmation(
      context,
      title: InvestorStrings.of(context).reviewWithdrawalRequest,
      illustration: ShehnatArt.withdraw,
      summary: InvestorStrings.of(context)
          .infoWithdrawalReviewMessage(usdFromCents(cents), bank.label),
      cancelLabel: InvestorStrings.of(context).back,
      confirmLabel: InvestorStrings.of(context).confirmRequest,
    );
    if (mounted && approved) await cubit.confirm(bank: bank, input: input);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocListener<WithdrawalCubit, WithdrawalState>(
    listenWhen: (previous, current) =>
        previous.receipt == null && current.receipt != null,
    listener: (context, state) {
      final scope = context.read<FinancialScope>();
      if (!scope.isClosed) scope.refreshWalletReads();
    },
    child: BlocBuilder<WithdrawalCubit, WithdrawalState>(
      builder: (context, state) {
        final cubit = context.read<WithdrawalCubit>();
        final data = state.data;
        final bank = _bank == null
            ? data?.options.preferredBank
            : data?.options.banks
                  .where(
                    (b) => b.id == _bank?.id && b.version == _bank?.version,
                  )
                  .firstOrNull;
        final canRequest =
            data != null &&
            data.canRequest &&
            context.watch<AccessBloc>().state.canOpenWalletCommands;
        final recorded = data?.history.items
            .where((item) => item.id == state.receipt?.id)
            .firstOrNull;
        return JourneyPage(
          id: 'WAL-05',
          title: InvestorStrings.of(context).withdraw,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvestorNotice(
                message:
                    InvestorStrings.of(context).requestAnInternalWithdrawalHold,
              ),
              const SizedBox(height: ShehnatSpace.space2),
              if (state.busy) const InvestorLoading(showLabel: false),
            if (state.error != null)
              InvestorNotice(
                message: state.error!,
                tone: ShehnatCalloutTone.error,
              ),
            if (state.receipt != null) ...[
              InvestorArtPanel(
                title: InvestorStrings.of(context).requestRecorded,
                illustration: ShehnatArt.documents,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ShehnatMetricGroup(
                      maxColumns: 1,
                      items: [
                        ShehnatDisplayValue(
                          InvestorStrings.of(context).infoRequestReference,
                          state.receipt!.id,
                        ),
                      ],
                    ),
                    // Amount and state come from the server's own record.
                    if (recorded != null) ...[
                      ShehnatMetricGroup(
                        maxColumns: 1,
                        items: [
                          ShehnatDisplayValue(
                            InvestorStrings.of(context).infoRequestAmount,
                            usdFromCents(recorded.amountCents),
                            numeric: true,
                          ),
                        ],
                      ),
                      Text(
                        InvestorStrings.of(context)
                            .statusHold(recorded.status, recorded.holdStatus),
                      ),
                    ],
                    ShehnatCallout(
                      message: InvestorStrings.of(context)
                          .requestSubmittedForReview,
                    ),
                  ],
                ),
              ),
              ScreenButton(
                label: InvestorStrings.of(context).returnToWallet,
                illustration: ShehnatArt.wallet,
                onPressed: () => context.go('/wallet'),
              ),
            ] else if (state.intent != null) ...[
              ShehnatCallout(
                lead: InvestorStrings.of(context).savedWithdrawalRequest,
                message: InvestorStrings.of(
                  context,
                ).savedRequestPending(usdFromCents(state.intent!.amountCents)),
              ),
              ScreenButton(
                label: InvestorStrings.of(context).checkRecordedOutcome,
                onPressed: state.busy ? null : cubit.recoverRecorded,
              ),
              ScreenButton(
                label: InvestorStrings.of(context).retrySavedRequest,
                illustration: ShehnatArt.withdraw,
                onPressed: state.busy ? null : () => cubit.confirm(),
              ),
            ] else if (data != null) ...[
              ShehnatSummaryCard(
                title: InvestorStrings.of(context).withdraw,
                primary: ShehnatDisplayValue(
                  InvestorStrings.of(context).availableWalletBalance,
                  usdFromCents(data.wallet.walletBalanceCents),
                  numeric: true,
                ),
                metrics: [
                  ShehnatDisplayValue(
                    InvestorStrings.of(context).withdrawalHold,
                    usdFromCents(data.wallet.withdrawalHoldCents),
                    numeric: true,
                  ),
                ],
              ),
              Text(InvestorStrings.of(context).holdsNotAvailable),
              if (!data.options.enabled)
                ShehnatCallout(
                  message: InvestorStrings.of(context)
                      .withdrawalRequestsAreDisabledBy,
                  tone: ShehnatCalloutTone.attention,
                ),
              if (data.wallet.withdrawalRestricted)
                ShehnatCallout(
                  message: InvestorStrings.of(context)
                      .yourAccountHasAWithdrawal,
                  tone: ShehnatCalloutTone.attention,
                ),
              if (data.options.banks.isEmpty) ...[
                ShehnatCallout(
                  message: InvestorStrings.of(context)
                      .noEligibleVerifiedBankAccount,
                ),
                ScreenButton(
                  label: InvestorStrings.of(context).manageBankAccounts,
                  illustration: ShehnatArt.bank,
                  variant: ShehnatButtonVariant.secondary,
                  onPressed:
                      state.busy ||
                          !context
                              .watch<AccessBloc>()
                              .state
                              .canOpenWalletCommands
                      ? null
                      : () {
                          if (context
                                  .read<AccessBloc>()
                                  .state
                                  .canOpenWalletCommands &&
                              cubit.current()) {
                            context.go('/profile/bank-accounts');
                          }
                        },
                ),
              ] else ...[
              if (data.options.hasMoreBanks)
                ScreenButton(
                  label: InvestorStrings.of(context).loadMoreVerifiedBanks,
                  variant: ShehnatButtonVariant.secondary,
                  onPressed: state.busy ? null : cubit.loadMoreBanks,
                ),
              const SizedBox(height: ShehnatSpace.space2),
              ShehnatSectionHeader(
                title: InvestorStrings.of(context).infoWithdrawalBeneficiary,
              ),
              DropdownButton<VerifiedBank>(
                isExpanded: true,
                value: bank,
                itemHeight: null,
                hint: Text(InvestorStrings.of(context).selectVerifiedBank),
                items: [
                  for (final b in data.options.banks)
                    DropdownMenuItem(
                      value: b,
                      child: Text(
                        b.isDefault == true ? '${b.label} · Default' : b.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: canRequest && !state.busy
                    ? (b) => setState(() => _bank = b)
                    : null,
              ),
              const SizedBox(height: ShehnatSpace.space2),
              TextField(
                controller: _amount,
                enabled: canRequest && !state.busy,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: InvestorStrings.of(context).amountUsd,
                ),
              ),
              const SizedBox(height: ShehnatSpace.space2),
              ScreenButton(
                label: InvestorStrings.of(context).reviewRequest,
                illustration: ShehnatArt.withdraw,
                onPressed: canRequest && !state.busy && bank != null
                    ? () => _review(cubit, data, bank)
                    : null,
              ),
              ],
            ],
            ScreenButton(
              label: InvestorStrings.of(context).refreshWithdrawalInformation,
              variant: ShehnatButtonVariant.secondary,
              onPressed: state.busy ? null : cubit.load,
            ),
            if (data != null) ...[
              ShehnatSectionHeader(
                title: InvestorStrings.of(context).withdrawalHistory,
              ),
              if (data.history.items.isEmpty)
                ShehnatEmptyState(
                  title: InvestorStrings.of(context).noRecordedWithdrawals,
                  illustration: ShehnatArt.withdraw,
                ),
              for (final item in data.history.items)
                InvestorCompactPanel(
                  title: InvestorStrings.of(context).infoRequestDetails,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ShehnatTransactionTile(
                        title: InvestorStrings.of(context).infoRequestAmount,
                        amount: usdFromCents(item.amountCents),
                        timestamp: formatInstantText(context, item.createdAt),
                        status: Text(
                          InvestorStrings.of(context)
                              .statusHold(item.status, item.holdStatus),
                        ),
                      ),
                      Text(
                        item.statusExplanation,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      ShehnatMetricGroup(
                        maxColumns: 1,
                        items: [
                          ShehnatDisplayValue(
                            InvestorStrings.of(context)
                                .infoWithdrawalBeneficiary,
                            '${item.bankName ?? InvestorStrings.of(context).bankFallback} ${item.lastFour ?? ''}',
                          ),
                        ],
                      ),
                      if (item.payoutJournalId != null) ...[
                        ShehnatDataGrid(
                          maxColumns: 2,
                          children: [
                            ShehnatFact(
                              InvestorStrings.of(context)
                                  .bankTransferRecorded(formatDateText('${item.payoutSentOn}')),
                            ),
                            ShehnatFact(
                              InvestorStrings.of(context)
                                  .independentlyConfirmed(
                                    formatInstantText(
                                      context,
                                      '${item.payoutConfirmedAt}',
                                    ),
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              if (data.history.canLoadMore)
                ScreenButton(
                  label: InvestorStrings.of(context).loadOlderWithdrawals,
                  variant: ShehnatButtonVariant.secondary,
                  onPressed: state.busy ? null : cubit.loadMore,
                )
              else if (data.history.hasMore)
                Text(InvestorStrings.of(context).historyLimitReachedRefreshTo),
            ],
          ],
          ),
        );
      },
    ),
  );
}
