import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../../funding/domain/funding.dart';
import '../data/wallet_repository.dart';
import 'wallet_cubit.dart';

String _t(BuildContext context, String en, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

String _usd(BigInt cents) => 'USD ${fundingMoney(cents)}';

String _day(String timestamp) => timestamp.split('T').first;

String _withdrawalStatus(BuildContext context, String status) => switch (status) {
  'pending' => _t(context, 'Requested', 'تم الطلب'),
  'review' => _t(context, 'Waiting for owner approval', 'بانتظار موافقة المالك'),
  'approved' => _t(context, 'Approved', 'تمت الموافقة'),
  'processing' => _t(context, 'Being paid', 'قيد الدفع'),
  'paid' => _t(context, 'Paid', 'تم الدفع'),
  'failed' => _t(context, 'Failed — returned to your wallet', 'فشل — أُعيد المبلغ إلى محفظتك'),
  'rejected' => _t(context, 'Rejected — returned to your wallet', 'مرفوض — أُعيد المبلغ إلى محفظتك'),
  _ => status,
};

String _topUpStatus(BuildContext context, String status) => switch (status) {
  'credited' => _t(context, 'Credited', 'تمت الإضافة'),
  'reversed' => _t(context, 'Reversed', 'تم عكسه'),
  _ => status,
};

String _entryKind(BuildContext context, String kind) => switch (kind) {
  'wallet_topup' => _t(context, 'Top-up', 'إيداع'),
  'wallet_topup_reversal' => _t(context, 'Top-up reversed', 'عكس الإيداع'),
  'withdrawal_hold' => _t(context, 'Withdrawal requested', 'طلب سحب'),
  'withdrawal_release' => _t(context, 'Withdrawal returned', 'إعادة مبلغ السحب'),
  _ => kind.replaceAll('_', ' '),
};

String? _notice(BuildContext context, WalletNotice notice) => switch (notice) {
  WalletNotice.none => null,
  WalletNotice.requested => _t(context, 'Withdrawal requested. The amount is held until it is decided.', 'تم طلب السحب. المبلغ محجوز حتى صدور القرار.'),
  WalletNotice.refused => _t(context, 'The request was refused. Nothing was held.', 'تم رفض الطلب. لم يُحجز أي مبلغ.'),
  WalletNotice.unresolved => _t(context, 'The result is not known. Retry this request; do not make another.', 'النتيجة غير معروفة. أعد محاولة هذا الطلب ولا تنشئ طلباً آخر.'),
  WalletNotice.moreFailed => _t(context, 'Unable to load more.', 'تعذر تحميل المزيد.'),
  WalletNotice.unavailable => _t(context, 'Withdrawal requests are not available on this device.', 'طلبات السحب غير متاحة على هذا الجهاز.'),
};

/// The broker's Wallet: balance, history and Withdrawal requests.
class WalletPage extends StatelessWidget {
  const WalletPage({super.key, required this.repository, required this.onBankAccounts});
  final WalletRepository repository;
  final Future<void> Function() onBankAccounts;

  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ObjectKey(repository),
    create: (_) => WalletCubit(repository)..load(),
    child: _WalletBody(onBankAccounts),
  );
}

class _WalletBody extends StatefulWidget {
  const _WalletBody(this.onBankAccounts);
  final Future<void> Function() onBankAccounts;
  @override
  State<_WalletBody> createState() => _WalletBodyState();
}

class _WalletBodyState extends State<_WalletBody> {
  final _amount = TextEditingController();
  String? _bankId;
  bool _invalid = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _review(WalletCubit cubit, WalletSnapshot snapshot, PayoutBank bank) async {
    final amount = snapshot.amountFrom(_amount.text);
    setState(() => _invalid = amount == null);
    if (amount == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(_t(context, 'Request withdrawal', 'طلب سحب')),
        content: Text('${_usd(amount)} → ${bank.label}\n${_t(context,
          'The amount is held at once and sent after approval.', 'يُحجز المبلغ فوراً ويُرسل بعد الموافقة.')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(_t(context, 'Back', 'رجوع'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(_t(context, 'Confirm', 'تأكيد'))),
        ],
      ),
    );
    if (ok != true || !mounted || cubit.isClosed) return;
    await cubit.request(bank, amount);
    if (mounted && cubit.state.notice == WalletNotice.requested) _amount.clear();
  }

  List<Widget> _list<T>(BuildContext context, {
    required String title,
    required String empty,
    required WalletPageOf<T> page,
    required Widget Function(T) row,
    required VoidCallback? onMore,
  }) => [
    Padding(
      padding: const EdgeInsets.only(top: ShehnatSpace.space2),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    ),
    if (page.items.isEmpty) Text(empty),
    for (final item in page.items) row(item),
    if (page.next != null) TextButton(onPressed: onMore, child: Text(_t(context, 'Load more', 'تحميل المزيد'))),
  ];

  @override
  Widget build(BuildContext context) => BlocBuilder<WalletCubit, WalletState>(
    builder: (context, state) {
      final cubit = context.read<WalletCubit>();
      final current = cubit.repository.isCurrent;
      final snapshot = current ? state.snapshot : null;
      final notice = _notice(context, state.notice);
      final banks = snapshot?.banks.items ?? const <PayoutBank>[];
      final bank = banks.where((b) => b.id == _bankId).firstOrNull;
      final canRequest = snapshot != null && snapshot.canRequest && !state.busy &&
          state.pending == null && state.notice != WalletNotice.unavailable;
      return ListView(
        padding: const EdgeInsets.all(ShehnatSpace.space2),
        children: [
          if (state.busy) const LinearProgressIndicator(),
          if (notice != null) ShehnatCallout(message: notice),
          if (!state.busy && snapshot == null)
            ShehnatCallout(message: _t(context, 'Your wallet is unavailable.', 'محفظتك غير متاحة.')),
          Wrap(children: [
            TextButton(
              onPressed: () async {
                await widget.onBankAccounts();
                if (mounted && !cubit.isClosed) await cubit.load();
              },
              child: Text(_t(context, 'Bank accounts', 'الحسابات المصرفية')),
            ),
            TextButton(onPressed: state.busy ? null : cubit.load, child: Text(_t(context, 'Refresh', 'تحديث'))),
          ]),
          if (state.pending case final pending? when current) ...[
            ShehnatCallout(message: '${_t(context, 'Unconfirmed request', 'طلب غير مؤكد')}: ${_usd(BigInt.parse(pending.amountCents))}'),
            TextButton(onPressed: state.busy ? null : cubit.retry, child: Text(_t(context, 'Retry this request', 'إعادة محاولة هذا الطلب'))),
          ],
          if (snapshot != null) ...[
            if (snapshot.balance case final balance?) ...[
              BrokerHeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_t(context, 'Available', 'المتاح')}: ${_usd(balance.available)}',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
                    const SizedBox(height: 6),
                    Text('${_t(context, 'Held for withdrawals', 'محجوز للسحب')}: ${_usd(balance.held)}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: BrokerLedgerColors.goldOnBrand,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
                  ],
                ),
              ),
              const SizedBox(height: ShehnatSpace.space2),
              if (balance.restricted)
                ShehnatCallout(message: _t(context, 'Your account has a withdrawal restriction.', 'يوجد قيد على السحب من حسابك.')),
            ] else
              Text(_t(context, 'No money has reached your wallet yet.', 'لم يصل أي مبلغ إلى محفظتك بعد.')),
            if (!snapshot.requestsEnabled)
              ShehnatCallout(message: _t(context, 'Withdrawal requests are not open yet.', 'طلبات السحب غير مفعلة بعد.')),
            if (snapshot.canRequest && banks.isEmpty)
              ShehnatCallout(message: _t(context, 'Add a bank account and wait for verification to withdraw.', 'أضف حساباً مصرفياً وانتظر التحقق منه لتتمكن من السحب.')),
            if (snapshot.canRequest && banks.isNotEmpty && state.pending == null) ...[
              DropdownButton<String>(
                isExpanded: true,
                value: bank?.id,
                hint: Text(_t(context, 'Verified bank account', 'الحساب المصرفي الموثق')),
                items: [for (final b in banks) DropdownMenuItem(value: b.id, child: Text(b.label, overflow: TextOverflow.ellipsis))],
                onChanged: canRequest ? (value) => setState(() => _bankId = value) : null,
              ),
              if (snapshot.banks.next != null)
                TextButton(onPressed: state.busy ? null : () => cubit.more(WalletList.banks),
                  child: Text(_t(context, 'Load more accounts', 'تحميل المزيد من الحسابات'))),
              TextField(
                controller: _amount,
                enabled: canRequest,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _t(context, 'Amount (USD)', 'المبلغ (دولار)'),
                  errorText: _invalid ? _t(context, 'Enter an amount within your balance.', 'أدخل مبلغاً ضمن رصيدك.') : null,
                ),
              ),
              TextButton(
                onPressed: canRequest && bank != null ? () => _review(cubit, snapshot, bank) : null,
                child: Text(_t(context, 'Request withdrawal', 'طلب سحب')),
              ),
            ],
            ..._list<Withdrawal>(context,
              title: _t(context, 'Withdrawals', 'عمليات السحب'),
              empty: _t(context, 'No withdrawals yet.', 'لا توجد عمليات سحب.'),
              page: snapshot.withdrawals,
              onMore: state.busy ? null : () => cubit.more(WalletList.withdrawals),
              row: (w) => ListTile(key: ValueKey(w.id), title: Text(_usd(w.amount)),
                subtitle: Text('${_withdrawalStatus(context, w.status)} · ${_day(w.createdAt)}'))),
            ..._list<TopUp>(context,
              title: _t(context, 'Top-ups', 'الإيداعات'),
              empty: _t(context, 'No top-ups yet.', 'لا توجد إيداعات.'),
              page: snapshot.topUps,
              onMore: state.busy ? null : () => cubit.more(WalletList.topUps),
              row: (t) => ListTile(key: ValueKey(t.id), title: Text(_usd(t.amount)),
                subtitle: Text('${_topUpStatus(context, t.status)} · ${_day(t.createdAt)}'))),
            ..._list<WalletEntry>(context,
              title: _t(context, 'Wallet history', 'سجل المحفظة'),
              empty: _t(context, 'No wallet entries yet.', 'لا توجد حركات في المحفظة.'),
              page: snapshot.entries,
              onMore: state.busy ? null : () => cubit.more(WalletList.entries),
              row: (e) => ListTile(key: ValueKey(e.id), title: Text(_entryKind(context, e.kind)),
                subtitle: Text(_day(e.postedAt)), trailing: Text(_usd(e.amount)))),
          ],
        ],
      );
    },
  );
}
