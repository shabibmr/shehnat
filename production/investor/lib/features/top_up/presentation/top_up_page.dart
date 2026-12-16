import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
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
      return const ScaffoldPage(
        screenId: 'WAL-02',
        title: 'Add funds',
        purpose: 'Verified investor access is required.',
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
  Widget build(BuildContext context) => ScaffoldPage(
    screenId: 'WAL-02',
    title: 'Add funds',
    purpose: 'A transfer request does not credit the wallet.',
    children: current()
        ? [
            BlocListener<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
              listener: (context, state) {
                if (state is ReadReady<TopUpHistory>) {
                  context.read<TopUpCubit>().acknowledgeRefresh();
                }
              },
              child:
                  BlocBuilder<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
                    builder: (context, state) {
                      final page = state is ReadReady<TopUpHistory>
                          ? state.value
                          : null;
                      final instructions = page?.instructions;
                      if (page == null ||
                          !page.initiationEnabled ||
                          instructions == null) {
                        return const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ShehnatCallout(
                              lead: 'Payments not available',
                              message: 'Payment initiation is not available here. Manual bank top-ups are recorded and independently verified by authorized staff. Do not send money using this screen or an unverified payment instruction.',
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Manual bank funding requires staff verification of a USD transfer from an account in your own name. Managing a bank account does not initiate a payment.',
                            ),
                            ShehnatCallout(
                              message: 'A staff-recorded transfer may not appear here until it is approved. If a transfer is missing, refresh history and contact support with your existing transfer reference. Do not send another transfer to resolve missing history.',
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
              label: 'Manage bank accounts',
              onPressed: () {
                if (!current()) return;
                context.go('/profile/bank-accounts');
              },
            ),
            Text(InvestorStrings.of(context).paymentRequestHistory),
            const SizedBox(height: 12),
            BlocBuilder<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
              builder: (context, state) => switch (state) {
                ReadLoading<TopUpHistory>() => const InvestorLoading(
                  showLabel: false,
                ),
                ReadFailed<TopUpHistory>(:final error) => InvestorNotice(
                  message:
                      'Unable to load payment history. No payment was initiated.${safeSupportReference(error)}',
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
                        const ShehnatEmptyState(title: 'No payment requests'),
                      for (final item in value.items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ShehnatPanel(
                            title: usdFromCents(item.amountCents),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(InvestorStrings.of(context).recordedRequestStatus(item.status)),
                                Text(item.statusExplanation),
                                if (item.paymentReference != null)
                                  SelectableText(
                                    'Transfer reference: ${item.paymentReference}',
                                  ),
                                Text(item.createdAt),
                                if (item.expiresAt != null)
                                  Text(InvestorStrings.of(context).expires('${item.expiresAt}')),
                                SelectableText(InvestorStrings.of(context).request(item.id)),
                                if (item.creditJournalId != null)
                                  SelectableText(
                                    'Posted credit journal: ${item.creditJournalId}',
                                  ),
                                if (item.reversalJournalId != null)
                                  SelectableText(
                                    'Posted reversal journal: ${item.reversalJournalId}',
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (value.hasMore && !value.canLoadMore)
                        Text(InvestorStrings.of(context).showingTheLatest50Requests),
                      if (pageError != null)
                        InvestorNotice(
                          message:
                              'Unable to load older payment requests. Retry or refresh.${safeSupportReference(pageError)}',
                        ),
                      if (loadingMore)
                        const InvestorLoading(showLabel: false, more: true),
                      if (value.canLoadMore)
                        ScreenButton(
                          label: pageError == null
                              ? 'Load older payment requests'
                              : 'Retry older payment requests',
                          onPressed: loadingMore
                              ? null
                              : () {
                                  if (!current()) return;
                                  context.read<ReadBloc<TopUpHistory>>().add(
                                    const ReadMoreRequested(),
                                  );
                                },
                        ),
                      const ShehnatCallout(
                        message: 'Request status is not proof of external payment. Refer to the wallet ledger for posted balances.',
                      ),
                    ],
                  ),
              },
            ),
            const SizedBox(height: 16),
            ScreenButton(
              label: 'Refresh history',
              onPressed: () {
                if (!current()) return;
                context.read<ReadBloc<TopUpHistory>>().add(
                  const ReadRequested(),
                );
                refreshWallet();
              },
            ),
            ScreenButton(
              label: 'Return to wallet',
              onPressed: () {
                if (!current()) return;
                refreshWallet();
                context.go('/wallet');
              },
            ),
          ]
        : const [],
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
              (next.message?.startsWith('Proof received') ?? false)),
      listener: (context, state) {
        if (!current()) return;
        context.read<ReadBloc<TopUpHistory>>().add(const ReadRequested());
      },
      child: BlocBuilder<TopUpCubit, TopUpState>(
        builder: (context, state) {
          final local = state.receipt;
          final hidden =
              local != null && page.items.any((item) => item.id == local.id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(InvestorStrings.of(context).beneficiary(instructions.beneficiaryName)),
              Text(InvestorStrings.of(context).bank(instructions.bankName)),
              SelectableText(InvestorStrings.of(context).account(instructions.accountNumber)),
              if (instructions.swiftCode != null)
                SelectableText(InvestorStrings.of(context).swift('${instructions.swiftCode}')),
              const ShehnatCallout(
                message: 'Send the exact amount from an account in your own name. A bank charge taken before the money arrives is your cost. Uploading proof does not credit the wallet.',
              ),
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
        decoration: const InputDecoration(
          labelText: 'Amount to transfer (USD)',
        ),
      ),
      ScreenButton(
        label: 'Get transfer reference',
        onPressed: widget.busy
            ? null
            : () {
                if (!widget.current()) return;
                context.read<TopUpCubit>().requestReference(_amount.text);
              },
      ),
      const Text(
        'This gives you a reference. It does not send money and it does not credit the wallet.',
      ),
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
      Text(usdFromCents(receipt.amountCents)),
      SelectableText(InvestorStrings.of(context).transferReference(receipt.paymentReference)),
      const Text(
        'Send that exact amount with this reference, then upload the proof. Uploading proof does not credit the wallet.',
      ),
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
      Text(usdFromCents(item.amountCents)),
      SelectableText(InvestorStrings.of(context).transferReference('${item.paymentReference}')),
      Text(item.statusExplanation),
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
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'PDF and images',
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
    label: 'Upload transfer proof',
    onPressed: busy ? null : () => _pick(context),
  );
}
