import 'dart:async';

import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:file_selector/file_selector.dart';
import 'package:shehnat_investor/features/documents/pick_file.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import '../data/bank_account_data.dart';
import 'bank_accounts_cubit.dart';
import 'bank_history_panel.dart';

/// The party's own bank accounts. Finance verifies each one before money can
/// be sent to it.
class BankAccountsPage extends StatelessWidget {
  const BankAccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthBloc>();
    final access = context.read<AccessBloc>();
    final session = context.watch<AuthBloc>().state;
    final allowed = context.watch<AccessBloc>().state.canOpenWalletCommands;
    final screen = screenById('WAL-04');
    if (session is! AuthAuthenticated ||
        !allowed ||
        !auth.isCurrentSession(session.account)) {
      return JourneyPage(
        id: screen.id,
        title: InvestorStrings.of(context).screenTitle(screen.id),
        child: Text(
          InvestorStrings.of(context).verifiedInvestorAccessIsRequired,
        ),
      );
    }
    final api = context.watch<InvestorApi>();
    bool current() =>
        auth.isCurrentSession(session.account) &&
        !access.isClosed &&
        access.state.canOpenWalletCommands;
    return KeyedSubtree(
      key: ObjectKey(session.account),
      child: BlocProvider(
        key: ObjectKey(api),
        create: (_) => BankAccountsCubit(api, isCurrent: current)..load(),
        child: BlocBuilder<BankAccountsCubit, BankAccountsState>(
          builder: (context, state) {
            final cubit = context.read<BankAccountsCubit>();
            return JourneyPage(
              id: screen.id,
              title: InvestorStrings.of(context).screenTitle(screen.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: current()
                  ? [
                      if (state.busy) const InvestorLoading(showLabel: false),
                      if (state.message != null)
                        InvestorNotice(message: state.message!),
                      if (state.countries.isNotEmpty)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: ShehnatButton(
                            label: InvestorStrings.of(context).addBank,
                            onPressed:
                                state.busy || state.submissionUnconfirmed
                                ? null
                                : () => _openAddBank(context, cubit),
                          ),
                        ),
                      if (state.loadFailed)
                        InvestorNotice(
                          message: InvestorStrings.of(context)
                              .unableToLoadBankAccounts,
                          tone: ShehnatCalloutTone.error,
                        ),
                      if (!state.busy &&
                          !state.loadFailed &&
                          state.accounts.isEmpty)
                        ShehnatEmptyState(
                          title: InvestorStrings.of(context)
                              .noBankAccountsAddedYet,
                          illustration: ShehnatArt.bank,
                        ),
                      for (final account in state.accounts) ...[
                        InvestorCompactPanel(
                          title: account.bankName,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ShehnatMetricGroup(
                                minimumCellWidth: 136,
                                maxColumns: 2,
                                items: [
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(context)
                                        .infoAccountSuffix,
                                    account.lastFour == null
                                        ? InvestorStrings.of(context)
                                              .accountSuffixUnavailable
                                        : '•••• ${account.lastFour}',
                                  ),
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(context)
                                        .infoBankAccountStatus,
                                    account.statusLabel,
                                  ),
                                  if (account.bankBranch != null)
                                    ShehnatDisplayValue(
                                      InvestorStrings.of(context)
                                          .infoBankBranch,
                                      account.bankBranch!,
                                    ),
                                ],
                              ),
                              if (account.isDefault == true)
                                Text(InvestorStrings.of(context).defaultBank),
                              if ((account.status == 'rejected' ||
                                      account.status == 'returned') &&
                                  account.decisionReason != null)
                                InvestorNotice(
                                  message: account.decisionReason!,
                                  tone: ShehnatCalloutTone.attention,
                                ),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: IconButton(
                                  tooltip: InvestorStrings.of(context)
                                      .removeAccountTooltip(account.bankName),
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: state.busy
                                      ? null
                                      : () => _confirmRemove(
                                          context,
                                          cubit,
                                          account,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (account.status == 'returned')
                          Text(
                            InvestorStrings.of(context)
                                .correctTheDetailsBelowAnd,
                          ),
                        if (account.status == 'rejected')
                          Text(
                            InvestorStrings.of(context)
                                .aRejectedAccountRequiresA,
                          ),
                        if (account.status == 'verified' &&
                            account.isDefault == false)
                          ScreenButton(
                            label: InvestorStrings.of(context)
                                .setAsDefault(account.bankName),
                            onPressed: state.busy
                                ? null
                                : () => cubit.setDefault(account),
                          ),
                        if (account.verificationHistory.isNotEmpty)
                          ExpansionTile(
                            title: Text(
                              InvestorStrings.of(context)
                                  .recentVerificationHistory,
                            ),
                            children: [
                              for (final event in account.verificationHistory)
                                ListTile(
                                  title: Text(event.label),
                                  subtitle: Text(
                                    formatInstantText(
                                      context,
                                      event.recordedAt,
                                    ),
                                  ),
                                ),
                              if (account.verificationHistoryHasMore)
                                Text(
                                  InvestorStrings.of(context)
                                      .showingTheLatest20Recorded,
                                ),
                            ],
                          ),
                      ],
                      if (state.nextCursor != null)
                        ScreenButton(
                          label: InvestorStrings.of(context).loadMoreAccounts,
                          variant: ShehnatButtonVariant.secondary,
                          onPressed: state.busy ? null : cubit.more,
                        ),
                      BankHistoryPanel(api: api, current: current),
                      if (state.submissionUnconfirmed)
                        InvestorNotice(
                          message: InvestorStrings.of(context)
                              .refreshTheBankListBefore,
                        ),
                      ScreenButton(
                        label: InvestorStrings.of(context).refreshBankAccounts,
                        variant: ShehnatButtonVariant.secondary,
                        onPressed: state.busy ? null : cubit.load,
                      ),
                    ]
                  : const [],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openAddBank(BuildContext context, BankAccountsCubit cubit) {
    final pickFile = context.read<PickFile?>();
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _AddBankDialog(pickFile: pickFile),
      ),
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    BankAccountsCubit cubit,
    OwnBankAccount account,
  ) async {
    final confirmed = await showShehnatConfirmation(
      context,
      title: InvestorStrings.of(context).removeAccountTitle(account.bankName),
      summary: InvestorStrings.of(context).youWillNotBeAble,
      cancelLabel: InvestorStrings.of(context).keep,
      confirmLabel: InvestorStrings.of(context).remove,
      destructive: true,
      illustration: ShehnatArt.bank,
    );
    if (confirmed && !cubit.isClosed) await cubit.remove(account);
  }
}

class _AddBankDialog extends StatefulWidget {
  const _AddBankDialog({this.pickFile});
  final PickFile? pickFile;

  @override
  State<_AddBankDialog> createState() => _AddBankDialogState();
}

class _AddBankDialogState extends State<_AddBankDialog> {
  StreamSubscription<BankAccountsState>? _closed;

  @override
  void initState() {
    super.initState();
    // Signing out or losing access closes the cubit, and the form with it.
    _closed = context.read<BankAccountsCubit>().stream.listen(
      null,
      onDone: _close,
    );
  }

  @override
  void dispose() {
    unawaited(_closed?.cancel());
    super.dispose();
  }

  /// Safe to call twice: only a dialog that is still on top is closed.
  void _close() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<BankAccountsCubit, BankAccountsState>(
        // The page explains both of these, so the form gets out of the way.
        listener: (context, state) {
          if (state.loadFailed || state.submissionUnconfirmed) _close();
        },
        builder: (context, state) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ShehnatSpace.space4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AddAccountForm(
                    countries: state.countries,
                    busy: state.busy,
                    pickFile: widget.pickFile,
                    onAdded: _close,
                  ),
                  TextButton(
                    onPressed: _close,
                    child: Text(InvestorStrings.of(context).cancel),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _AddAccountForm extends StatefulWidget {
  const _AddAccountForm({
    required this.countries,
    required this.busy,
    required this.pickFile,
    required this.onAdded,
  });
  final List<({String id, String name})> countries;
  final bool busy;
  final PickFile? pickFile;
  final VoidCallback onAdded;

  @override
  State<_AddAccountForm> createState() => _AddAccountFormState();
}

class _AddAccountFormState extends State<_AddAccountForm> {
  final _bank = TextEditingController(),
      _holder = TextEditingController(),
      _branch = TextEditingController(),
      _iban = TextEditingController(),
      _number = TextEditingController(),
      _swift = TextEditingController();
  String? _country, _error;
  XFile? _proof;
  bool _preparing = false;
  bool get _busy => widget.busy || _preparing;

  @override
  void dispose() {
    for (final c in [_bank, _holder, _branch, _iban, _number, _swift]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _preparing = true;
      _error = null;
    });
    try {
      final file = await (widget.pickFile ?? openFile)(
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
      if (file != null && mounted) setState(() => _proof = file);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = InvestorStrings.of(context).unableToChooseTheProof,
        );
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final proof = _proof;
    final country = _country;
    final bank = _bank.text,
        holder = _holder.text,
        iban = _iban.text,
        number = _number.text,
        swift = _swift.text,
        branch = _branch.text;
    if (country == null ||
        !widget.countries.any((c) => c.id == country) ||
        proof == null ||
        [bank, holder, swift].any((v) => v.trim().isEmpty) ||
        (iban.trim().isEmpty && number.trim().isEmpty)) {
      setState(() => _error = InvestorStrings.of(context).fillInTheCountryBank);
      return;
    }
    final cubit = context.read<BankAccountsCubit>();
    setState(() {
      _preparing = true;
      _error = null;
    });
    try {
      final extension = proof.name.contains('.')
          ? proof.name.split('.').last.toLowerCase()
          : '';
      final length = await proof.length();
      if (!const {'pdf', 'jpg', 'jpeg', 'png'}.contains(extension) ||
          proof.name.length > 200 ||
          length <= 0 ||
          length > 5 * 1024 * 1024) {
        if (mounted) {
          setState(() => _error = InvestorStrings.of(context).chooseAPdfJpegOr);
        }
        return;
      }
      final bytes = await proof.readAsBytes();
      if (!mounted || cubit.isClosed || widget.busy) return;
      if (bytes.isEmpty ||
          bytes.length > 5 * 1024 * 1024 ||
          bytes.length != length) {
        setState(
          () => _error = InvestorStrings.of(context).theProofFileChangedOr,
        );
        return;
      }
      final accepted = await cubit.add(
        NewBankAccount(
          countryId: country,
          bankName: bank,
          holderName: holder,
          bankBranch: branch,
          iban: iban,
          accountNumber: number,
          swiftCode: swift,
          proofName: proof.name,
          proofBytes: bytes,
        ),
      );
      if (!mounted) return;
      if (accepted) {
        widget.onAdded();
      } else if (!cubit.isClosed) {
        setState(() => _error = cubit.state.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = InvestorStrings.of(context).unableToReadTheProof,
        );
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Widget _field(TextEditingController controller, String label, int limit) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          enabled: !_busy,
          maxLength: limit,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: label, counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ShehnatSectionHeader(title: InvestorStrings.of(context).addABankAccount),
      DropdownButtonFormField<String>(
        initialValue: widget.countries.any((c) => c.id == _country)
            ? _country
            : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: InvestorStrings.of(context).bankCountry,
        ),
        items: [
          for (final c in widget.countries)
            DropdownMenuItem(value: c.id, child: Text(c.name)),
        ],
        onChanged: _busy ? null : (v) => setState(() => _country = v),
      ),
      const SizedBox(height: 12),
      _field(_bank, InvestorStrings.of(context).bankName, 200),
      _field(
        _branch,
        InvestorStrings.of(context).bankBranchNameIfApplicable,
        200,
      ),
      _field(_holder, InvestorStrings.of(context).accountHolderName, 200),
      _field(_iban, InvestorStrings.of(context).ibanIfTheAccountHas, 50),
      _field(_number, InvestorStrings.of(context).accountNumberIfThereIs, 50),
      _field(_swift, InvestorStrings.of(context).infoSwiftBic, 20),
      if (_proof != null) Text(InvestorStrings.of(context).proof(_proof!.name)),
      ScreenButton(
        label: InvestorStrings.of(context).chooseBankProof,
        illustration: ShehnatArt.documents,
        onPressed: _busy ? null : _pick,
      ),
      Text(InvestorStrings.of(context).aRecentBankStatementOr),
      if (_error != null) InvestorNotice(message: _error!),
      ScreenButton(
        label: InvestorStrings.of(context).submitForVerification,
        illustration: ShehnatArt.documents,
        onPressed: _busy ? null : _submit,
      ),
    ],
  );
}
