import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:shehnat_investor/features/documents/pick_file.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocProvider, BlocBuilder, BlocListener, ReadContext, WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import '../data/top_up_history.dart';
import 'top_up_cubit.dart';

class AddFundsPage extends StatelessWidget {
  const AddFundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthBloc>();
    final access = context.read<AccessBloc>();
    final session = context.watch<AuthBloc>().state;
    final allowed = context.watch<AccessBloc>().state.canOpenWalletCommands;
    if (session is! AuthAuthenticated ||
        !allowed ||
        !auth.isCurrentSession(session.account)) {
      return JourneyPage(
        id: 'WAL-02',
        title: InvestorStrings.of(context).addFunds,
        child: Text(
          InvestorStrings.of(context).verifiedInvestorAccessIsRequired,
        ),
      );
    }
    final api = context.watch<InvestorApi>();
    final scope = context.read<FinancialScope>();
    bool current() =>
        auth.isCurrentSession(session.account) &&
        !access.isClosed &&
        access.state.canOpenWalletCommands &&
        !scope.isClosed;
    Future<TopUpHistory> load({String? before}) async {
      if (!current()) throw const SessionRevoked();
      final page = TopUpHistory.fromJson(
        await api.topUpHistory(before: before),
      );
      if (!current()) throw const SessionRevoked();
      return page;
    }

    return KeyedSubtree(
      key: ObjectKey(session.account),
      child: BlocProvider<ReadBloc<TopUpHistory>>(
        key: ObjectKey(api),
        create: (_) => ReadBloc<TopUpHistory>(
          () => load(),
          loadMore: (page) async => page.canLoadMore
              ? page.append(await load(before: page.nextCursor))
              : page,
        )..add(const ReadRequested()),
        child: BlocProvider<TopUpCubit>(
          create: (_) => TopUpCubit(api),
          child: _TopUpView(
            current: current,
            refreshWallet: () {
              if (current()) scope.refreshWalletReads();
            },
          ),
        ),
      ),
    );
  }
}

class _TopUpView extends StatelessWidget {
  const _TopUpView({required this.current, required this.refreshWallet});
  final bool Function() current;
  final VoidCallback refreshWallet;

  @override
  Widget build(BuildContext context) => JourneyPage(
    id: 'WAL-02',
    title: InvestorStrings.of(context).addFunds,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: current()
          ? [
              InvestorNotice(
                message: InvestorStrings.of(context).aTransferRequestDoesNot,
              ),
              const SizedBox(height: ShehnatSpace.space2),
              BlocListener<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
              listener: (context, state) {
                if (state is ReadReady<TopUpHistory>) {
                  context.read<TopUpCubit>().reconcile(state.value);
                }
              },
              child:
                  BlocBuilder<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
                    builder: (context, state) {
                      // Loading and failure are reported with the history
                      // below; neither means payments are switched off.
                      if (state is! ReadReady<TopUpHistory>) {
                        return const SizedBox.shrink();
                      }
                      final page = state.value;
                      final instructions = page.instructions;
                      if (!page.initiationEnabled ||
                          instructions == null) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ShehnatCallout(
                              lead: InvestorStrings.of(context)
                                  .paymentsNotAvailable,
                              message: InvestorStrings.of(context)
                                  .paymentInitiationIsNotAvailable,
                            ),
                            SizedBox(height: 16),
                            Text(
                              InvestorStrings.of(context)
                                  .manualBankFundingRequiresStaff,
                            ),
                            ShehnatCallout(
                              message: InvestorStrings.of(context)
                                  .aStaffRecordedTransferMay,
                            ),
                          ],
                        );
                      }
                      return _TransferRequest(
                        instructions: instructions,
                        page: page,
                        current: current,
                      );
                    },
                  ),
            ),
            ScreenButton(
              label: InvestorStrings.of(context).manageBankAccounts,
              illustration: ShehnatArt.bank,
              variant: ShehnatButtonVariant.secondary,
              onPressed: () {
                if (!current()) return;
                context.go('/profile/bank-accounts');
              },
            ),
            ShehnatSectionHeader(
              title: InvestorStrings.of(context).paymentRequestHistory,
            ),
            const SizedBox(height: 12),
            BlocBuilder<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
              builder: (context, state) => switch (state) {
                ReadLoading<TopUpHistory>() => const InvestorLoading(
                  showLabel: false,
                ),
                ReadFailed<TopUpHistory>(:final error) => InvestorNotice(
                  message: InvestorStrings.of(context)
                      .unableToLoadPaymentHistory(safeSupportReference(error)),
                ),
                ReadReady<TopUpHistory>(
                  :final value,
                  :final loadingMore,
                  :final pageError,
                ) =>
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (value.items.isEmpty)
                        ShehnatEmptyState(
                          title: InvestorStrings.of(context).noPaymentRequests,
                          illustration: ShehnatArt.addFunds,
                        ),
                      for (final item in value.items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: InvestorCompactPanel(
                            title: InvestorStrings.of(context)
                                .infoRequestDetails,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ShehnatTransactionTile(
                                  title: InvestorStrings.of(context)
                                      .infoRequestAmount,
                                  amount: usdFromCents(item.amountCents),
                                  timestamp: formatInstantText(
                                    context,
                                    item.createdAt,
                                  ),
                                  status: Text(
                                    InvestorStrings.of(context)
                                        .recordedRequestStatus(item.status),
                                  ),
                                ),
                                Text(
                                  item.statusExplanation,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (item.paymentReference != null)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(minHeight: 48),
                                    child: SelectableText(
                                      InvestorStrings.of(context)
                                          .transferReferenceLine(
                                            '${item.paymentReference}',
                                          ),
                                    ),
                                  ),
                                if (item.expiresAt != null)
                                  ShehnatMetricGroup(
                                    maxColumns: 1,
                                    items: [
                                      ShehnatDisplayValue(
                                        InvestorStrings.of(context)
                                            .infoExpiresAt,
                                        formatInstantText(
                                          context,
                                          item.expiresAt!,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (value.hasMore && !value.canLoadMore)
                        Text(
                          InvestorStrings.of(context)
                              .showingTheLatest50Requests,
                        ),
                      if (pageError != null)
                        InvestorNotice(
                          message: InvestorStrings.of(context)
                              .unableToLoadOlderPayment(
                                safeSupportReference(pageError),
                              ),
                        ),
                      if (loadingMore)
                        const InvestorLoading(showLabel: false, more: true),
                      if (value.canLoadMore)
                        ScreenButton(
                          label: pageError == null
                              ? InvestorStrings.of(context)
                                    .loadOlderPaymentRequests
                              : InvestorStrings.of(context)
                                    .retryOlderPaymentRequests,
                          variant: ShehnatButtonVariant.secondary,
                          onPressed: loadingMore
                              ? null
                              : () {
                                  if (!current()) return;
                                  context.read<ReadBloc<TopUpHistory>>().add(
                                    const ReadMoreRequested(),
                                  );
                                },
                        ),
                    ],
                  ),
              },
            ),
            const SizedBox(height: 16),
            ScreenButton(
              label: InvestorStrings.of(context).refreshHistory,
              variant: ShehnatButtonVariant.secondary,
              onPressed: () {
                if (!current()) return;
                context.read<ReadBloc<TopUpHistory>>().add(
                  const ReadRequested(),
                );
                refreshWallet();
              },
            ),
            ScreenButton(
              label: InvestorStrings.of(context).returnToWallet,
              illustration: ShehnatArt.wallet,
              variant: ShehnatButtonVariant.secondary,
              onPressed: () {
                if (!current()) return;
                refreshWallet();
                context.go('/wallet');
              },
            ),
          ]
        : const [],
    ),
  );
}

class _TransferRequest extends StatelessWidget {
  const _TransferRequest({
    required this.instructions,
    required this.page,
    required this.current,
  });
  final FundingInstructions instructions;
  final TopUpHistory page;
  final bool Function() current;

  @override
  Widget build(BuildContext context) {
    TopUpRequest? open;
    for (final item in page.items) {
      if (item.paymentReference != null &&
          (item.status == 'pending' || item.status == 'review')) {
        open = item;
        break;
      }
    }
    return BlocListener<TopUpCubit, TopUpState>(
      listenWhen: (previous, next) =>
          next.receipt?.id != previous.receipt?.id ||
          (previous.busy &&
              !next.busy &&
              next.message == const InvestorStrings().proofReceivedNoCredit),
      listener: (context, state) {
        if (!current()) return;
        context.read<ReadBloc<TopUpHistory>>().add(const ReadRequested());
      },
      child: BlocBuilder<TopUpCubit, TopUpState>(
        builder: (context, state) {
          final local = state.receipt;
          final hidden =
              local != null && page.items.any((item) => item.id == local.id);
          final shown =
              open != null || (local != null && !hidden);
          final step = open?.status == 'review' ? 2 : (shown ? 1 : 0);
          final copy = InvestorStrings.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(copy.usdWireOnly),
              const SizedBox(height: ShehnatSpace.space1),
              ShehnatStepper(
                steps: [
                  for (final (i, title) in [
                    copy.depositStepReference,
                    copy.depositStepSend,
                    copy.depositStepCheck,
                  ].indexed)
                    ShehnatMilestone(
                      title: title,
                      state: i < step
                          ? ShehnatStepState.done
                          : i == step
                          ? ShehnatStepState.current
                          : ShehnatStepState.upcoming,
                    ),
                ],
              ),
              const SizedBox(height: ShehnatSpace.space2),
              InvestorArtPanel(
                title: InvestorStrings.of(context).infoBankInstructions,
                illustration: ShehnatArt.bank,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      InvestorStrings.of(context)
                          .beneficiary(instructions.beneficiaryName),
                    ),
                    Text(
                      InvestorStrings.of(context).bank(instructions.bankName),
                    ),
                    const Divider(),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: SelectableText(
                        InvestorStrings.of(context)
                            .account(instructions.accountNumber),
                      ),
                    ),
                    if (instructions.swiftCode != null)
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: SelectableText(
                          InvestorStrings.of(context)
                              .swift('${instructions.swiftCode}'),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: ShehnatSpace.space2),
              ShehnatCallout(
                message: InvestorStrings.of(context).sendTheExactAmountFrom,
              ),
              const SizedBox(height: ShehnatSpace.space2),
              if (state.message != null)
                InvestorNotice(message: state.message!),
              if (open != null)
                _OpenTransfer(
                  item: open,
                  busy: state.busy || state.submissionUnconfirmed,
                  current: current,
                )
              else if (local != null && !hidden)
                _ReceiptPanel(
                  receipt: local,
                  busy: state.busy || state.submissionUnconfirmed,
                  current: current,
                )
              else
                _AmountForm(
                  busy: state.busy || state.submissionUnconfirmed,
                  current: current,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AmountForm extends StatefulWidget {
  const _AmountForm({required this.busy, required this.current});
  final bool busy;
  final bool Function() current;
  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  final _amount = TextEditingController();
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _amount,
        enabled: !widget.busy,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: InvestorStrings.of(context).amountToTransferUsd,
        ),
      ),
      const SizedBox(height: ShehnatSpace.space2),
      ScreenButton(
        label: InvestorStrings.of(context).getTransferReference,
        illustration: ShehnatArt.addFunds,
        onPressed: widget.busy
            ? null
            : () {
                if (!widget.current()) return;
                context.read<TopUpCubit>().requestReference(_amount.text);
              },
      ),
      Text(InvestorStrings.of(context).thisGivesYouAReference),
    ],
  );
}

class _ReceiptPanel extends StatelessWidget {
  const _ReceiptPanel({
    required this.receipt,
    required this.busy,
    required this.current,
  });
  final FundingReceipt receipt;
  final bool busy;
  final bool Function() current;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ShehnatReceiptCard(
        title: InvestorStrings.of(context).infoRequestDetails,
        amount: ShehnatDisplayValue(
          InvestorStrings.of(context).infoRequestAmount,
          usdFromCents(receipt.amountCents),
          numeric: true,
        ),
        referenceLabel: InvestorStrings.of(context).infoTransferReference,
        reference: receipt.paymentReference,
        status: Text(
          InvestorStrings.of(context).recordedRequestStatus(receipt.status),
        ),
        details: [
          ShehnatDisplayValue(
            InvestorStrings.of(context).infoRequestReference,
            receipt.id,
          ),
        ],
      ),
      Text(InvestorStrings.of(context).sendThatExactAmountWith),
      if (receipt.status == 'awaiting_proof')
        _ProofButton(requestId: receipt.id, busy: busy, current: current),
    ],
  );
}

class _OpenTransfer extends StatelessWidget {
  const _OpenTransfer({
    required this.item,
    required this.busy,
    required this.current,
  });
  final TopUpRequest item;
  final bool busy;
  final bool Function() current;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ShehnatReceiptCard(
        title: InvestorStrings.of(context).infoRequestDetails,
        amount: ShehnatDisplayValue(
          InvestorStrings.of(context).infoRequestAmount,
          usdFromCents(item.amountCents),
          numeric: true,
        ),
        referenceLabel: InvestorStrings.of(context).infoTransferReference,
        reference: item.paymentReference!,
        status: Text(item.statusExplanation),
        details: [
          ShehnatDisplayValue(
            InvestorStrings.of(context).infoRequestReference,
            item.id,
          ),
        ],
      ),
      if (item.status == 'pending')
        _ProofButton(requestId: item.id, busy: busy, current: current)
      else
        Text(InvestorStrings.of(context).proofIsWithStaff),
    ],
  );
}

class _ProofButton extends StatelessWidget {
  const _ProofButton({
    required this.requestId,
    required this.busy,
    required this.current,
  });
  final String requestId;
  final bool busy;
  final bool Function() current;

  Future<void> _pick(BuildContext context) async {
    if (busy || !current()) return;
    try {
      final file = await (context.read<PickFile?>() ?? openFile)(
        acceptedTypeGroups: [
          XTypeGroup(
            label: InvestorStrings.of(context).pdfAndImages,
            extensions: ['pdf', 'jpg', 'jpeg', 'png'],
            mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'],
            uniformTypeIdentifiers: [
              'com.adobe.pdf',
              'public.jpeg',
              'public.png',
            ],
          ),
        ],
      );
      if (file == null || !context.mounted || !current()) return;
      final extension = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : '';
      final mime = switch (extension) {
        'pdf' => 'application/pdf',
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        _ => null,
      };
      final length = await file.length();
      final bytes = await file.readAsBytes();
      if (!context.mounted ||
          !current() ||
          mime == null ||
          bytes.length != length) {
        if (context.mounted) {
          context.read<TopUpCubit>().uploadProof(
            requestId: requestId,
            filename: file.name,
            mimeType: 'application/octet-stream',
            bytes: Uint8List(0),
          );
        }
        return;
      }
      await context.read<TopUpCubit>().uploadProof(
        requestId: requestId,
        filename: file.name,
        mimeType: mime,
        bytes: bytes,
      );
    } catch (_) {
      if (context.mounted) {
        context.read<TopUpCubit>().uploadProof(
          requestId: requestId,
          filename: 'proof',
          mimeType: 'application/octet-stream',
          bytes: Uint8List(0),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ScreenButton(
    label: InvestorStrings.of(context).uploadTransferProof,
    illustration: ShehnatArt.documents,
    onPressed: busy ? null : () => _pick(context),
  );
}
