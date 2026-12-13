import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'demo_session.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main() => runApp(const InvestorDemoApp());

class InvestorDemoApp extends StatelessWidget {
  const InvestorDemoApp({super.key, this.clock, this.lifetime = const Duration(minutes: 30)});
  final DateTime Function()? clock;
  final Duration lifetime;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SHEHNAT Demo',
    theme: shehnatTheme(),
    home: _DemoHome(clock: clock ?? DateTime.now, lifetime: lifetime),
  );
}

class _DemoHome extends StatefulWidget {
  const _DemoHome({required this.clock, required this.lifetime});
  final DateTime Function() clock;
  final Duration lifetime;
  @override
  State<_DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<_DemoHome> with WidgetsBindingObserver {
  DemoSession? _session;
  Timer? _expiry;
  final _amount = TextEditingController();
  int _tab = 0;
  String? _message;
  bool _expired = false;
  String? _preview;
  static const _previews = <String, String>{
    'Sign-in and registration': 'Fictional account only. Real sign-in, registration and consent submission are disabled.',
    'KYC and verification': 'Sample verification status: verified for walkthrough only. Document upload and identity collection are disabled.',
    'Shipment details': 'Sample agricultural shipment. Fictional listing; no real offer or return is represented.',
    'Investment details': 'Practice contributions only. No settlement, claim or live investment record exists.',
    'Bank accounts': 'Fixed fictional bank reference DEMO-BANK-01. No real bank details, verification documents or account submission.',
    'Shipment progress': 'Illustrative shipment milestones only. No real shipment, settlement date or investor entitlement.',
    'Wallet statement': 'Local practice entries only. This is not a financial statement, receipt or payment confirmation.',
    'Add funds': 'Deposits and payment providers are disabled in this demo.',
    'Withdraw funds': 'Bank selection, bank details and payouts are disabled in this demo.',
    'Profile': 'DEMO-ACCOUNT — fictional profile. No personal information is collected.',
    'Notifications': 'Sample notice: Welcome to the synthetic walkthrough. No delivery or read marker reaches a server.',
    'Equity and treasury': 'Illustrative navigation only. No shareholder entitlement, projected return or real distribution is represented.',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiry?.cancel();
    _amount.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkExpiry();
  }

  void _checkExpiry() {
    final session = _session;
    if (session != null && !session.activeAt(widget.clock())) _end(expired: true);
  }

  void _start() {
    _expiry?.cancel();
    _amount.clear();
    setState(() {
      _session = DemoSession(startedAt: widget.clock(), lifetime: widget.lifetime);
      _tab = 0;
      _preview = null;
      _message = null;
      _expired = false;
    });
    _expiry = Timer(widget.lifetime, () {
      if (mounted) _end(expired: true);
    });
  }

  void _end({bool expired = false}) {
    _expiry?.cancel();
    _amount.clear();
    setState(() {
      _session = null;
      _tab = 0;
      _preview = null;
      _message = null;
      _expired = expired;
    });
  }

  void _simulate() {
    _checkExpiry();
    final session = _session;
    if (session == null) return;
    try {
      session.simulate(_amount.text, widget.clock());
      _amount.clear();
      setState(() => _message = 'Practice entry recorded locally. No real money moved.');
    } on FormatException catch (error) {
      setState(() => _message = error.message);
    } on StateError {
      _end(expired: true);
    }
  }

  void _act(void Function(DemoSession, DateTime) action) {
    _checkExpiry();
    final session = _session;
    if (session == null) return;
    final now = widget.clock();
    if (!session.activeAt(now)) {
      _end(expired: true);
      return;
    }
    setState(() => action(session, now));
  }

  List<Widget> _sampleActions(DemoSession session) {
    switch (_preview) {
      case 'Sign-in and registration':
        return [
          const Text('Fixed fictional identity: DEMO-ACCOUNT. No credentials needed.'),
          FilledButton(
            onPressed: session.sampleConsent ? null : () => _act((s, now) => s.acceptSampleConsent(now)),
            child: const Text('Acknowledge sample consent'),
          ),
          if (session.sampleConsent) const Text('Sample consent acknowledged locally.'),
        ];
      case 'KYC and verification':
        return [
          Text(session.sampleKycReviewed ? 'Sample checklist reviewed locally.' : 'Sample checklist: fictional identity and eligibility only.'),
          FilledButton(
            onPressed: session.sampleConsent && !session.sampleKycReviewed ? () => _act((s, now) => s.reviewSampleKyc(now)) : null,
            child: const Text('Review sample checklist'),
          ),
          if (!session.sampleConsent) const Text('Acknowledge sample consent on the registration screen first.'),
        ];
      case 'Shipment details':
        return [
          Text('Remaining sample capacity: ${demoUsd(session.remainingCents)}'),
          FilledButton(onPressed: () {
            _checkExpiry();
            if (_session != null) setState(() { _preview = null; _tab = 1; _message = null; });
          }, child: const Text('Explore practice contribution')),
        ];
      case 'Investment details':
        return [
          Text('Total practice contributions: ${demoUsd(session.participatedCents)}'),
          if (session.contributions.isEmpty) const Text('No practice entries yet.'),
          for (final cents in session.contributions) Text('Practice entry: ${demoUsd(cents)}'),
        ];
      case 'Bank accounts':
        return [
          const Text('Fictional bank reference: DEMO-BANK-01'),
          FilledButton(onPressed: session.sampleBankReviewed ? null : () => _act((s, now) => s.reviewSampleBank(now)), child: const Text('Review fictional bank')),
          if (session.sampleBankReviewed) const Text('Bank example reviewed locally. No bank account added.'),
        ];
      case 'Shipment progress':
        return [
          const Text('Illustrative milestones: funding, shipment, sale, collection, settlement review.'),
          const Text('No milestone or payment is confirmed for a real shipment.'),
          FilledButton(onPressed: session.sampleProgressReviewed ? null : () => _act((s, now) => s.reviewSampleProgress(now)), child: const Text('Review fictional milestones')),
          if (session.sampleProgressReviewed) const Text('Milestone example reviewed locally. No payout recorded.'),
        ];
      case 'Wallet statement':
        return [
          Text('Practice opening balance: ${demoUsd(DemoSession.initialWalletCents)}'),
          Text('Practice debits: ${demoUsd(session.practiceDebitCents)}'),
          Text('Practice closing balance: ${demoUsd(session.walletCents)}'),
          if (session.contributions.isEmpty) const Text('No practice entries yet.'),
          for (final cents in session.contributions) Text('Local practice debit: ${demoUsd(cents)}'),
          const Text('No external payment or settlement receipt.'),
        ];
      case 'Add funds':
        return [
          const Text('Fictional example only: USD 100.00. No provider or payment entry.'),
          FilledButton(onPressed: session.sampleFundingReviewed ? null : () => _act((s, now) => s.reviewSampleFunding(now)), child: const Text('Review fictional top-up')),
          if (session.sampleFundingReviewed) const Text('Example reviewed. Wallet unchanged.'),
        ];
      case 'Withdraw funds':
        return [
          const Text('Fictional example only: USD 25.00. No bank information or payout.'),
          FilledButton(onPressed: session.sampleWithdrawalReviewed ? null : () => _act((s, now) => s.reviewSampleWithdrawal(now)), child: const Text('Review fictional withdrawal')),
          if (session.sampleWithdrawalReviewed) const Text('Example reviewed. Wallet unchanged.'),
        ];
      case 'Profile':
        return [Text('Sample consent: ${session.sampleConsent ? 'reviewed' : 'not reviewed'}'), Text('Sample checklist: ${session.sampleKycReviewed ? 'reviewed' : 'not reviewed'}')];
      case 'Notifications':
        return [
          Text(session.noticeRead ? 'Sample notice: read' : 'Sample notice: unread'),
          FilledButton(onPressed: session.noticeRead ? null : () => _act((s, now) => s.readSampleNotice(now)), child: const Text('Mark sample notice read')),
        ];
      case 'Equity and treasury':
        return [
          FilledButton(onPressed: session.sampleTreasuryViewed ? null : () => _act((s, now) => s.viewSampleTreasury(now)), child: const Text('View fictional treasury example')),
          if (session.sampleTreasuryViewed) const Text('Sample distribution history: no entries. No real entitlement.'),
        ];
      default:
        return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return Scaffold(
      appBar: AppBar(title: const Text('SHEHNAT | Demo only')),
      body: SafeArea(child: Column(children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: const Text('DEMO • Synthetic data only • No real account, funds or transactions',
            textAlign: TextAlign.center),
        ),
        Expanded(child: ListView(padding: const EdgeInsets.all(24), children: [
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (session == null) ...[
                Text('Investor walkthrough', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 16),
                if (_expired) const Text('Demo session expired. Practice data was discarded.'),
                const Text('Explore a fictional investor account. No sign-in, personal documents, payment details or live credentials are required.'),
                const SizedBox(height: 16),
                FilledButton(onPressed: _start, child: const Text('Start demo session')),
              ] else ...[
                const Text('Synthetic investor • DEMO-ACCOUNT'),
                const SizedBox(height: 12),
                if (_preview != null) ...[
                  Text(_preview!, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  Text(_previews[_preview!]!),
                  ..._sampleActions(session),
                  TextButton(onPressed: () {
                    _checkExpiry();
                    if (_session != null) setState(() => _preview = null);
                  }, child: const Text('Back to walkthrough')),
                ] else if (_tab == 0) ...[
                  Text('Sample portfolio', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  Text('Practice contribution: ${demoUsd(session.participatedCents)}'),
                  Text('Fictional wallet: ${demoUsd(session.walletCents)}'),
                  const Text('No real investment or projected return.'),
                ] else if (_tab == 1) ...[
                  Text(DemoSession.opportunityName, style: Theme.of(context).textTheme.headlineSmall),
                  const Text('Fictional opportunity — not available for investment.'),
                  const SizedBox(height: 12),
                  Text('Sample remaining capacity: ${demoUsd(session.remainingCents)}'),
                  TextField(controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Practice amount (USD)')),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _simulate, child: const Text('Simulate contribution')),
                  if (_message != null) Text(_message!),
                ] else ...[
                  Text('Fictional wallet', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  Text('Sample balance: ${demoUsd(session.walletCents)}'),
                  const Text('Deposits, withdrawals and external payments are unavailable.'),
                  for (final cents in session.contributions) Text('Local practice debit: ${demoUsd(cents)}'),
                ],
                const SizedBox(height: 24),
                DropdownButton<String>(
                  isExpanded: true,
                  hint: const Text('Explore sample screens'),
                  value: _preview,
                  items: _previews.keys.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                  onChanged: (name) {
                    _checkExpiry();
                    if (_session != null) setState(() { _preview = name; _message = null; _amount.clear(); });
                  },
                ),
                OutlinedButton(onPressed: _start, child: const Text('Reset demo')),
                TextButton(onPressed: _end, child: const Text('End demo session')),
              ],
            ]),
          )),
        ])),
      ])),
      bottomNavigationBar: session == null ? null : NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) {
          _checkExpiry();
          if (_session != null) setState(() { _tab = index; _preview = null; _message = null; _amount.clear(); });
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.local_shipping_outlined), label: 'Opportunities'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Wallet'),
        ],
      ),
    );
  }
}
