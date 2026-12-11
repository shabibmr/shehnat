import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/funding.dart';
import '../data/funding_repository.dart';

class ListingFundingPage extends StatefulWidget {
  const ListingFundingPage({super.key, required this.repository, required this.listingId});
  final FundingRepository repository;
  final String listingId;
  @override
  State<ListingFundingPage> createState() => _ListingFundingPageState();
}

class _ListingFundingPageState extends State<ListingFundingPage> {
  late Future<(FundingSnapshot, DepositIntent?)> _data;
  bool _busy = false, _uncertain = false;
  int _generation = 0;
  Future<(FundingSnapshot, DepositIntent?)> _load() async {
    final repo = widget.repository, id = widget.listingId;
    final snapshot = await repo.load(id);
    return (snapshot, await repo.pending(id));
  }
  @override
  void initState() { super.initState(); _data = _load(); }
  @override
  void didUpdateWidget(covariant ListingFundingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.repository, oldWidget.repository) || widget.listingId != oldWidget.listingId) {
      _generation++; _busy = false; _uncertain = false; _data = _load();
    }
  }
  Future<void> _pay(FundingSnapshot snapshot, DepositIntent? pending) async {
    if (_busy) return;
    final generation = _generation, repo = widget.repository, id = widget.listingId;
    setState(() => _busy = true);
    try {
      final amount = pending == null ? snapshot.progress.deposit : fundingCents(pending.amountCents);
      final confirmed = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        title: Text(pending == null ? 'Confirm wallet deposit' : 'Retry existing deposit'),
        content: Text('USD ${fundingMoney(amount)}. ${pending == null
          ? 'This will request the exact required deposit from your internal wallet.'
          : 'The original payment key and amount will be reused. No new payment is created.'}'),
        actions: [
          ShehnatButton(label: 'Cancel', variant: ShehnatButtonVariant.secondary, onPressed: () => Navigator.pop(c, false)),
          ShehnatButton(label: 'Confirm', onPressed: () => Navigator.pop(c, true)),
        ],
      ));
      if (confirmed != true || !mounted || generation != _generation) return;
      if (pending == null) {
        await repo.pay(snapshot);
      } else {
        await repo.retryPending(id);
      }
      if (mounted && generation == _generation) {
        setState(() { _uncertain = false; _data = _load(); });
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() { _uncertain = true; _data = _load(); });
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<(FundingSnapshot, DepositIntent?)>(
    key: ValueKey((widget.repository, widget.listingId)), future: _data,
    builder: (context, result) {
      if (result.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (result.hasError || !result.hasData) return Center(child: ShehnatEmptyState(
        title: 'Funding unavailable',
        action: ShehnatButton(label: 'Refresh', onPressed: _busy ? null : () => setState(() => _data = _load())),
      ));
      final (snapshot, pending) = result.data!;
      final f = snapshot.progress, asOf = snapshot.loadedAt.toUtc().toIso8601String();
      return ListView(padding: const EdgeInsets.all(ShehnatSpace.space2), children: [
        ShehnatDocHeader(title: 'Capital and funding', subtitle: f.status.replaceAll('_',' ')),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatKpiCard(label: 'Funding raised', value: fundingMoney(f.raised), currency: 'USD',
          asOf: asOf, source: 'Server funding summary'),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: 'Funding progress', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LinearProgressIndicator(value: f.progress),
          for (final e in {'Funding target': f.target, 'Remaining': f.remaining, 'Required manager deposit': f.deposit}.entries)
            ShehnatMoneyRow(label: e.key, amount: fundingMoney(e.value), currency: 'USD', asOf: asOf, source: 'Server funding summary'),
          if (f.fullyRaised) const ShehnatCallout(message: 'Funding target reached. Shipment activation still requires server authorization.'),
          if (snapshot.deadline != null) Text('Deposit deadline (UTC): ${snapshot.deadline!.toIso8601String()}'),
          if (snapshot.overdue(DateTime.now())) const ShehnatCallout(message: 'Deposit deadline has passed. Refresh for the current listing status.'),
        ])),
        const SizedBox(height: ShehnatSpace.space2),
        if (f.waived) ShehnatPanel(title: 'Approved shareholder waiver', child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Manager deposit waived by approved terms. No broker payment or override.'),
            if (f.standIn != null) ShehnatMoneyRow(label: 'Treasury stand-in amount', amount: fundingMoney(f.standIn!),
              currency: 'USD', asOf: asOf, source: 'Approved disclosure'),
            const ShehnatCallout(message: 'Stand-in amount is not confirmation of treasury payment.'),
          ],
        )) else ShehnatPanel(title: 'Internal wallet deposit', child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (snapshot.wallet != null)
              ShehnatMoneyRow(label: 'Wallet balance', amount: fundingMoney(snapshot.wallet!.balance),
                currency: 'USD', asOf: asOf, source: 'Server wallet'),
            if (snapshot.shortfall != null && snapshot.shortfall! > BigInt.zero)
              Text('Wallet shortfall: USD ${fundingMoney(snapshot.shortfall!)}'),
            if (snapshot.wallet?.enabled != true || snapshot.wallet?.restricted != false)
              const ShehnatCallout(message: 'Financial execution is unavailable or restricted.'),
            if (_uncertain || pending != null)
              const ShehnatCallout(message: 'Previous deposit outcome requires confirmation. Do not start another payment.'),
            ShehnatButton(label: pending == null ? 'Pay required deposit' : 'Retry original deposit',
              loading: _busy,
              onPressed: !_busy && (pending != null ? snapshot.wallet?.enabled == true && snapshot.wallet?.restricted == false
                : !_uncertain && snapshot.canDeposit(DateTime.now())) ? () => _pay(snapshot, pending) : null),
          ],
        )),
        const SizedBox(height: ShehnatSpace.space2),
        if (const {'cancelled','withdrawn'}.contains(f.status))
          const ShehnatCallout(message: 'Listing closed. Detailed refund and treasury reconciliation status is not available through this broker endpoint.'),
        ShehnatButton(label: 'Refresh', variant: ShehnatButtonVariant.secondary,
          onPressed: _busy ? null : () => setState(() => _data = _load())),
      ]);
    },
  );
}
