import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'demo_session.dart';

void main() => runApp(const InvestorDemoApp());

class InvestorDemoApp extends StatelessWidget {
  const InvestorDemoApp({super.key, this.clock, this.lifetime = const Duration(minutes: 30)});
  final DateTime Function()? clock;
  final Duration lifetime;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SHEHNAT Demo',
    theme: ThemeData(colorSchemeSeed: const Color(0xff15644c), useMaterial3: true),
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
                  TextButton(onPressed: () => setState(() => _preview = null), child: const Text('Back to walkthrough')),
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
