import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../data/bank_account_repository.dart';
import 'bank_accounts_cubit.dart';

String _t(BuildContext context, String en, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

String _status(BuildContext context, String status) => switch (status) {
  'verified' => _t(context, 'Verified', 'تم التحقق'),
  'rejected' => _t(context, 'Rejected', 'مرفوض'),
  'returned' => _t(context, 'Returned for correction', 'معاد للتصحيح'),
  _ => _t(context, 'Waiting for verification', 'بانتظار التحقق'),
};

String? _message(BuildContext context, BankAccountsState state) {
  final reason = switch (state.code) {
    'invalid_iban' => _t(context, 'The IBAN is not valid.', 'رقم الآيبان غير صالح.'),
    'invalid_account_number' => _t(context, 'The account number is not valid.', 'رقم الحساب غير صالح.'),
    'account_number_or_iban_required' => _t(context, 'Enter an IBAN or an account number.', 'أدخل رقم الآيبان أو رقم الحساب.'),
    'invalid_swift_code' => _t(context, 'The SWIFT/BIC code is not valid.', 'رمز السويفت غير صالح.'),
    'bank_country_restricted' => _t(context, 'Accounts in this country cannot be accepted.', 'لا يمكن قبول حسابات من هذا البلد.'),
    'fresh_bank_proof_required' => _t(context, 'Upload fresh proof before submitting again.', 'أرفق إثباتًا جديدًا قبل إعادة الإرسال.'),
    'invalid_bank_proof' => _t(context, 'The proof document could not be used.', 'تعذر استخدام مستند الإثبات.'),
    'bank_account_exists' => _t(context, 'This account is already on your list.', 'هذا الحساب موجود في قائمتك.'),
    'withdrawal_open' => _t(context, 'This account has an open withdrawal and cannot be removed yet.', 'لا يمكن حذف هذا الحساب لوجود طلب سحب مفتوح.'),
    _ => null,
  };
  return switch (state.notice) {
    BankNotice.none => null,
    BankNotice.submitted => _t(context, 'Account submitted. It can be used after verification.', 'تم إرسال الحساب. يمكن استخدامه بعد التحقق.'),
    BankNotice.removed => _t(context, 'Account removed.', 'تم حذف الحساب.'),
    BankNotice.moreFailed => _t(context, 'Unable to load more accounts.', 'تعذر تحميل المزيد من الحسابات.'),
    BankNotice.addFailed => reason ?? _t(context, 'The account was not confirmed. Refresh, then try again.', 'لم يتم تأكيد الحساب. حدّث الصفحة ثم حاول مرة أخرى.'),
    BankNotice.removeFailed => reason ?? _t(context, 'The removal was not confirmed. Check the list.', 'لم يتم تأكيد الحذف. تحقق من القائمة.'),
  };
}

/// The broker's own bank accounts. Finance verifies each one before money can
/// be sent to it.
class BankAccountsPage extends StatelessWidget {
  const BankAccountsPage({super.key, required this.repository});
  final BankAccountRepository repository;

  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ObjectKey(repository),
    create: (_) => BankAccountsCubit(repository)..load(),
    child: BlocBuilder<BankAccountsCubit, BankAccountsState>(
      builder: (context, state) {
        final cubit = context.read<BankAccountsCubit>();
        final snapshot = repository.isCurrent ? state.snapshot : null;
        final message = _message(context, state);
        return ListView(
          padding: const EdgeInsets.all(ShehnatSpace.space2),
          children: [
            if (state.busy) const LinearProgressIndicator(),
            if (message != null) ShehnatCallout(message: message),
            if (!state.busy && snapshot == null)
              ShehnatCallout(message: _t(context, 'Bank accounts are unavailable.', 'الحسابات المصرفية غير متاحة.')),
            if (snapshot != null) ...[
              if (snapshot.accounts.isEmpty) Text(_t(context, 'No bank accounts added yet.', 'لم تتم إضافة حسابات مصرفية.')),
              for (final account in snapshot.accounts) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ShehnatTokens.of(context).surface,
                    border: Border.all(color: BrokerLedgerColors.line),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(account.bankName, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                                BrokerStatusPill(
                                  status: account.status == 'verified' ? 'settled' : account.status,
                                  label: _status(context, account.status),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (account.lastFour != null) '•••• ${account.lastFour}',
                                _status(context, account.status),
                                if (account.status == 'rejected' || account.status == 'returned') ?account.decisionReason,
                              ].join(' · '),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ShehnatTokens.of(context).inkMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _t(context, 'Remove ${account.bankName}', 'حذف ${account.bankName}'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: state.busy ? null : () => _confirmRemove(context, cubit, account),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (snapshot.nextCursor != null)
                TextButton(onPressed: state.busy ? null : cubit.more, child: Text(_t(context, 'Load more accounts', 'تحميل المزيد'))),
              _AddAccountForm(countries: snapshot.countries, busy: state.busy),
            ],
            TextButton(onPressed: state.busy ? null : cubit.load, child: Text(_t(context, 'Refresh', 'تحديث'))),
          ],
        );
      },
    ),
  );

  Future<void> _confirmRemove(BuildContext context, BankAccountsCubit cubit, BankAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(_t(context, 'Remove ${account.bankName}?', 'حذف ${account.bankName}؟')),
        content: Text(_t(context, 'You will not be able to withdraw to this account.', 'لن تتمكن من السحب إلى هذا الحساب.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(_t(context, 'Keep', 'إبقاء'))),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: Text(_t(context, 'Remove', 'حذف'))),
        ],
      ),
    );
    if (confirmed == true && !cubit.isClosed) await cubit.remove(account);
  }
}

class _AddAccountForm extends StatefulWidget {
  const _AddAccountForm({required this.countries, required this.busy});
  final List<({String id, String name})> countries;
  final bool busy;
  @override
  State<_AddAccountForm> createState() => _AddAccountFormState();
}

class _AddAccountFormState extends State<_AddAccountForm> {
  final _bank = TextEditingController(), _holder = TextEditingController(),
      _iban = TextEditingController(), _number = TextEditingController(), _swift = TextEditingController();
  String? _country;
  XFile? _proof;
  bool _incomplete = false, _badFile = false;

  @override
  void dispose() {
    for (final c in [_bank, _holder, _iban, _number, _swift]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'PDF and images', extensions: ['pdf', 'jpg', 'jpeg', 'png'], mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'], uniformTypeIdentifiers: ['com.adobe.pdf', 'public.jpeg', 'public.png']),
    ]);
    if (file != null && mounted) setState(() => _proof = file);
  }

  Future<void> _submit() async {
    final proof = _proof, country = _country;
    final incomplete = country == null || proof == null ||
        [_bank, _holder, _swift].any((c) => c.text.trim().isEmpty) ||
        (_iban.text.trim().isEmpty && _number.text.trim().isEmpty);
    setState(() { _incomplete = incomplete; _badFile = false; });
    if (incomplete) return;
    final cubit = context.read<BankAccountsCubit>();
    final length = await proof.length();
    if (length <= 0 || length > 5 * 1024 * 1024) {
      if (mounted) setState(() => _badFile = true);
      return;
    }
    final bytes = await proof.readAsBytes();
    if (!mounted || cubit.isClosed) return;
    await cubit.add(NewBankAccount(
      countryId: country, bankName: _bank.text, holderName: _holder.text, iban: _iban.text,
      accountNumber: _number.text, swiftCode: _swift.text, proofName: proof.name, proofBytes: bytes,
    ));
  }

  Widget _field(TextEditingController controller, String label, int limit) => Padding(
    padding: const EdgeInsets.only(bottom: ShehnatSpace.space1),
    child: TextField(controller: controller, enabled: !widget.busy, maxLength: limit,
      autocorrect: false, enableSuggestions: false,
      decoration: InputDecoration(labelText: label, counterText: '')),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(_t(context, 'Add a bank account', 'إضافة حساب مصرفي'), style: Theme.of(context).textTheme.titleMedium),
      DropdownButtonFormField<String>(
        initialValue: _country,
        isExpanded: true,
        decoration: InputDecoration(labelText: _t(context, 'Bank country', 'بلد البنك')),
        items: [for (final c in widget.countries) DropdownMenuItem(value: c.id, child: Text(c.name))],
        onChanged: widget.busy ? null : (v) => setState(() => _country = v),
      ),
      const SizedBox(height: ShehnatSpace.space1),
      _field(_bank, _t(context, 'Bank name', 'اسم البنك'), 200),
      _field(_holder, _t(context, 'Account holder name', 'اسم صاحب الحساب'), 200),
      _field(_iban, _t(context, 'IBAN (if the account has one)', 'رقم الآيبان (إن وجد)'), 50),
      _field(_number, _t(context, 'Account number (if there is no IBAN)', 'رقم الحساب (إن لم يوجد آيبان)'), 50),
      _field(_swift, _t(context, 'SWIFT/BIC', 'رمز السويفت'), 20),
      if (_proof != null) Text(_proof!.name),
      ShehnatButton(label: _t(context, 'Choose bank proof', 'اختر إثبات الحساب'), variant: ShehnatButtonVariant.secondary, onPressed: widget.busy ? null : _pick),
      Text(_t(context, 'A recent bank statement or bank letter showing your name and the account number.', 'كشف حساب أو خطاب بنكي حديث يوضح اسمك ورقم الحساب.')),
      if (_incomplete) ShehnatCallout(message: _t(context, 'Fill in the country, bank, holder, SWIFT/BIC, an IBAN or account number, and attach proof.', 'أدخل البلد والبنك وصاحب الحساب ورمز السويفت ورقم الآيبان أو الحساب، وأرفق الإثبات.')),
      if (_badFile) ShehnatCallout(message: _t(context, 'Choose a PDF, JPEG or PNG file up to 5 MiB.', 'اختر ملف PDF أو JPEG أو PNG لا يتجاوز 5 ميغابايت.')),
      const SizedBox(height: ShehnatSpace.space1),
      ShehnatButton(label: _t(context, 'Submit for verification', 'إرسال للتحقق'), loading: widget.busy, onPressed: widget.busy ? null : _submit),
    ],
  );
}
