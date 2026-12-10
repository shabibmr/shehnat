import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';

import 'data.dart';
import 'submission.dart';

String _amount(String cents) => usdFromCents(cents).replaceFirst(r'$', '');
String get _today => DateTime.now().toUtc().toIso8601String().substring(0, 10);
const _gap = SizedBox(height: 24);

class JourneyPage extends StatelessWidget {
  const JourneyPage({
    super.key,
    required this.id,
    required this.title,
    required this.child,
    this.refresh,
  });
  final String id, title;
  final Widget child;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    appBar: AppBar(
      title: Text(title),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: 'Refresh',
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        key: ValueKey('$id:$title'),
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}

class _AsyncView<T> extends StatelessWidget {
  const _AsyncView({
    required this.value,
    required this.retry,
    required this.builder,
  });
  final AsyncValue<T> value;
  final VoidCallback retry;
  final Widget Function(T) builder;
  @override
  Widget build(BuildContext c) => value.when(
    loading: () => const Column(
      children: [
        LinearProgressIndicator(),
        SizedBox(height: 16),
        Text('Loading…'),
      ],
    ),
    error: (e, s) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatCallout(lead: 'Unable to load', message: participationError(e)),
        const SizedBox(height: 16),
        ShehnatButton(label: 'Try again', onPressed: retry),
        if (e is ApiException && e.status == 403)
          TextButton(
            onPressed: () => c.push('/kyc/status'),
            child: const Text('View verification status'),
          ),
      ],
    ),
    data: builder,
  );
}

class _ReadView<T> extends StatelessWidget {
  const _ReadView({required this.bloc, required this.builder});
  final ReadBloc<T> bloc;
  final Widget Function(T) builder;

  @override
  Widget build(BuildContext context) => BlocBuilder<ReadBloc<T>, ReadState<T>>(
    bloc: bloc,
    builder: (context, state) => _AsyncView<T>(
      value: switch (state) {
        ReadLoading<T>() => AsyncLoading<T>(),
        ReadReady<T>(:final value) => AsyncData<T>(value),
        ReadFailed<T>(:final error) => AsyncError<T>(error, StackTrace.empty),
      },
      retry: () => bloc.add(const ReadRequested()),
      builder: builder,
    ),
  );
}

class _ListingTile extends StatelessWidget {
  const _ListingTile(this.listing);
  final ListingSummary listing;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: ShehnatPanel(
      title: listing.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Funding target · USD ${_amount(listing.fundingTargetCents)}'),
          const SizedBox(height: 8),
          Text(
            'Minimum participation · USD ${_amount(listing.minimumInvestmentCents)}',
          ),
          const SizedBox(height: 16),
          ShehnatButton(
            label: 'View opportunity',
            onPressed: () => c.push('/shipments/${listing.id}'),
            variant: ShehnatButtonVariant.secondary,
          ),
        ],
      ),
    ),
  );
}

class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) => JourneyPage(
    id: 'DASH-01',
    title: 'Overview',
    refresh: () {
      ref.read(walletProvider).add(const ReadRequested());
      ref.read(listingsProvider).add(const ReadRequested());
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReadView(
          bloc: ref.watch(walletProvider),
          builder: (w) => ShehnatKpiCard(
            label: 'Available wallet balance',
            value: _amount(w.walletBalanceCents),
            currency: w.currency,
            asOf: _today,
            source: 'Internal wallet ledger',
            signature: true,
          ),
        ),
        _gap,
        Text('Explore opportunities', style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 16),
        _ReadView(
          bloc: ref.watch(listingsProvider),
          builder: (items) => items.isEmpty
              ? const ShehnatEmptyState(
                  title: 'No opportunities available',
                  body: 'New approved opportunities will appear here.',
                )
              : Column(
                  children: [
                    for (final item in items.take(3)) _ListingTile(item),
                  ],
                ),
        ),
        ShehnatButton(
          label: 'View all opportunities',
          onPressed: () => c.go('/shipments'),
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}

class ShipmentsPage extends ConsumerWidget {
  const ShipmentsPage({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) => JourneyPage(
    id: 'SHP-01',
    title: 'Opportunities',
    refresh: () => ref.read(listingsProvider).add(const ReadRequested()),
    child: _ReadView(
          bloc: ref.watch(listingsProvider),
      builder: (items) => items.isEmpty
          ? const ShehnatEmptyState(
              title: 'No opportunities available',
              body: 'Check back for approved listings.',
            )
          : Column(children: [for (final item in items) _ListingTile(item)]),
    ),
  );
}

class ShipmentDetailPage extends ConsumerWidget {
  const ShipmentDetailPage({super.key, required this.listingId});
  final String listingId;
  @override
  Widget build(BuildContext c, WidgetRef ref) => JourneyPage(
    id: 'SHP-03',
    title: 'Opportunity details',
    refresh: () => ref.read(listingProvider(listingId)).add(const ReadRequested()),
    child: _ReadView(
          bloc: ref.watch(listingProvider(listingId)),
      builder: (d) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(d.listing.name, style: Theme.of(c).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('${d.origin} → ${d.destination}'),
          _gap,
          ShehnatPanel(
            title: 'Funding overview',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.status == 'live' &&
                          BigInt.parse(d.remainingCents) > BigInt.zero
                      ? 'Funding open'
                      : 'Funding unavailable',
                ),
                _line('Funding target', d.listing.fundingTargetCents),
                _line('Funds raised', d.raisedCents),
                _line('Remaining funding', d.remainingCents),
              ],
            ),
          ),
          _gap,
          ShehnatPanel(
            title: 'Participation terms',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(
                  'Minimum participation',
                  d.listing.minimumInvestmentCents,
                ),
                Text(
                  'Investor share · ${d.listing.investorProfitPct}% of net profit allocated across contributions',
                ),
                const SizedBox(height: 12),
                Text(
                  'Planned cycle · ${d.listing.cycleDays} days after full funding',
                ),
                const SizedBox(height: 12),
                Text(
                  'Expected sale proceeds · USD ${_amount(d.listing.expectedSaleCents)}',
                ),
                const SizedBox(height: 12),
                Text(
                  'Deal Broker deposit · ${d.listing.managerCapitalPct}% of the funding target',
                ),
              ],
            ),
          ),
          _gap,
          const ShehnatCallout(
            lead: 'Understand the risk',
            message: 'Expected figures are projections, not guaranteed outcomes. Capital is at risk. Fees and profit or loss allocation follow the listing’s approved financial rules.',
          ),
          const SizedBox(height: 16),
          Text(
            'Approved terms reference: ${d.approvedVersionId}',
            style: Theme.of(c).textTheme.bodySmall,
          ),
          Text(
            'Financial rules: ${d.ruleCode} · revision ${d.ruleRevision}',
            style: Theme.of(c).textTheme.bodySmall,
          ),
          _gap,
          ShehnatButton(
            label: 'Review participation',
            onPressed:
                d.status == 'live' &&
                    BigInt.parse(d.remainingCents) > BigInt.zero
                ? () => c.push('/shipments/$listingId/invest')
                : null,
          ),
        ],
      ),
    ),
  );
  Widget _line(String label, String cents) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text('$label · USD ${_amount(cents)}'),
  );
}

class InvestPage extends ConsumerStatefulWidget {
  const InvestPage({super.key, required this.listingId});
  final String listingId;
  @override
  ConsumerState<InvestPage> createState() => _InvestState();
}

class _InvestState extends ConsumerState<InvestPage> {
  final _form = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  String? _reviewAmount;
  PendingContribution? _pending;
  ContributionReceipt? _receipt;
  String? _error;
  bool _busy = false, _accepted = false;
  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _confirm(
    ParticipationContext data,
    PendingContribution? existing,
  ) async {
    if (_busy ||
        !_accepted ||
        !data.eligible ||
        !data.wallet.financialExecutionEnabled ||
        data.wallet.currency != 'USD') {
      return;
    }
    final api = ref.read(investorApiProvider),
        store = ref.read(pendingStoreProvider);
    final hadPriorPending = existing != null;
    final pending =
        existing ??
        PendingContribution(
          amountCents: _reviewAmount!,
          key: newContributionKey(),
        );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Persist BEFORE sending. Any uncertain outcome stays locked to this exact
      // account/listing/amount/key across retries, navigation and app restarts.
      await store.write(data.account.id, widget.listingId, pending);
      if (!mounted) return;
      setState(() => _pending = pending);
      final receipt = ContributionReceipt.fromJson(
        await api.contribute(
          widget.listingId,
          pending.amountCents,
          idempotencyKey: pending.key,
        ),
      );
      if (!mounted) return;
      setState(() => _receipt = receipt);
      // A storage cleanup error cannot turn a confirmed server receipt into a
      // failed contribution. A surviving pending record replays the same key.
      try {
        await store.clear(data.account.id, widget.listingId);
      } catch (_) {
        /* Retain replay protection. */
      }
      if (!mounted) return;
      ref.read(walletProvider).add(const ReadRequested());
      ref.invalidate(transactionsProvider);
      ref.invalidate(portfolioProvider);
      ref.invalidate(holdingProvider(widget.listingId));
      ref.invalidate(listingProvider(widget.listingId));
      ref.read(listingsProvider).add(const ReadRequested());
    } catch (e) {
      final definitiveFirstRejection =
          !hadPriorPending &&
          e is ApiException &&
          ((e.status >= 400 && e.status < 500 && e.status != 408) ||
              e.code == 'financial_execution_disabled');
      if (definitiveFirstRejection) {
        try {
          await store.clear(data.account.id, widget.listingId);
          if (mounted) setState(() => _pending = null);
        } catch (_) {
          /* Retain the original key if cleanup cannot be saved. */
        }
      }
      if (mounted) setState(() => _error = participationError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    if (_receipt case final receipt?) {
      return JourneyPage(
        id: 'SHP-11',
        title: 'Contribution confirmed',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ShehnatStatusChip(status: ShehnatStatus.funded),
            _gap,
            ShehnatKpiCard(
              label: 'Funds committed',
              value: _amount(_pending!.amountCents),
              currency: 'USD',
              asOf: _today,
              source: 'Confirmed contribution',
              signature: true,
            ),
            _gap,
            SelectableText('Contribution reference: ${receipt.contributionId}'),
            const SizedBox(height: 12),
            SelectableText('Ledger reference: ${receipt.journalId}'),
            if (receipt.replayed) ...[
              const SizedBox(height: 12),
              const Text(
                'The existing contribution was recovered. It was not posted again.',
              ),
            ],
            _gap,
            const ShehnatCallout(
              message: 'This confirmation records an internal wallet-to-listing ledger contribution. It does not confirm an external bank transfer.',
            ),
            _gap,
            ShehnatButton(
              label: 'View in portfolio',
              onPressed: () => c.go('/portfolio/${widget.listingId}'),
            ),
            const SizedBox(height: 16),
            ShehnatButton(
              label: 'View wallet',
              onPressed: () => c.go('/wallet'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        ),
      );
    }
    return PopScope(
      canPop: !_busy,
      child: JourneyPage(
        id: 'SHP-11',
        title: 'Participate',
        refresh: _busy
            ? null
            : () => ref.invalidate(participationProvider(widget.listingId)),
        child: _AsyncView(
          value: ref.watch(participationProvider(widget.listingId)),
          retry: () => ref.invalidate(participationProvider(widget.listingId)),
          builder: (data) {
            final pending = _pending ?? data.pending,
                reviewAmount = pending?.amountCents ?? _reviewAmount;
            final canReview =
                data.eligible &&
                data.wallet.currency == 'USD' &&
                data.detail.status == 'live' &&
                BigInt.parse(data.detail.remainingCents) > BigInt.zero;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  data.detail.listing.name,
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  'Available wallet balance · USD ${_amount(data.wallet.walletBalanceCents)}',
                ),
                const SizedBox(height: 8),
                Text(
                  'Remaining funding · USD ${_amount(data.detail.remainingCents)}',
                ),
                _gap,
                if (!data.eligible)
                  const ShehnatCallout(
                    lead: 'Verification required',
                    message: 'An active, approved investor account is required to participate.',
                  ),
                if (!data.wallet.financialExecutionEnabled) ...[
                  const ShehnatCallout(
                    lead: 'Participation is not available yet',
                    message: 'You can review the opportunity. Confirmation is unavailable until participation is enabled.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (pending != null) ...[
                  const ShehnatCallout(
                    lead: 'Unconfirmed submission',
                    message: 'A previous request may have reached the server. Retry the same contribution to retrieve its result. Do not submit a different amount until it is resolved.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (reviewAmount == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatTextField(
                          key: const Key('participation-amount'),
                          label: 'Participation amount (USD)',
                          controller: _amountController,
                          enabled: canReview && !_busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          helperText:
                              'Minimum USD ${_amount(data.detail.listing.minimumInvestmentCents)}. You may fund the exact remainder if it is below the minimum.',
                          validator: (v) {
                            try {
                              return validateContribution(
                                centsFromUsd(v ?? ''),
                                data.wallet.walletBalanceCents,
                                data.detail.remainingCents,
                                data.detail.listing.minimumInvestmentCents,
                              );
                            } on FormatException catch (e) {
                              return e.message;
                            }
                          },
                        ),
                        _gap,
                        ShehnatButton(
                          label: 'Review contribution',
                          onPressed: canReview
                              ? () {
                                  if (_form.currentState!.validate()) {
                                    setState(() {
                                      _reviewAmount = centsFromUsd(
                                        _amountController.text,
                                      );
                                      _error = null;
                                    });
                                  }
                                }
                              : null,
                        ),
                      ],
                    ),
                  )
                else ...[
                  ShehnatPanel(
                    title: 'Review your contribution',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Participation amount · USD ${_amount(reviewAmount)}',
                          style: Theme.of(c).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        Text('Wallet debit · USD ${_amount(reviewAmount)}'),
                        const SizedBox(height: 12),
                        Text(
                          'Investor share · ${data.detail.listing.investorProfitPct}% of net profit allocated across contributions',
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Financial rules · ${data.detail.ruleCode}, revision ${data.detail.ruleRevision}',
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No projected payout is promised. Settlement fees and profit or loss follow the approved terms.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'I have reviewed the terms and understand that capital is at risk.',
                    ),
                    value: _accepted,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _accepted = v ?? false),
                  ),
                  if (_error != null) ...[
                    ShehnatCallout(lead: 'Not confirmed', message: _error!),
                    const SizedBox(height: 16),
                  ],
                  ShehnatButton(
                    label: pending == null
                        ? 'Confirm contribution'
                        : 'Retry same contribution',
                    loading: _busy,
                    onPressed:
                        !_busy &&
                            _accepted &&
                            data.eligible &&
                            data.wallet.financialExecutionEnabled &&
                            data.wallet.currency == 'USD'
                        ? () => _confirm(data, pending)
                        : null,
                  ),
                  if (pending == null && !_busy)
                    TextButton(
                      onPressed: () => setState(() {
                        _reviewAmount = null;
                        _accepted = false;
                      }),
                      child: const Text('Edit amount'),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class PortfolioPage extends ConsumerWidget {
  const PortfolioPage({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) => JourneyPage(
    id: 'INV-01',
    title: 'Portfolio',
    refresh: () => ref.invalidate(portfolioProvider),
    child: _AsyncView(
      value: ref.watch(portfolioProvider),
      retry: () => ref.invalidate(portfolioProvider),
      builder: (json) {
        final items = json.items;
        return items.isEmpty
            ? ShehnatEmptyState(
                title: 'No contributions yet',
                body: 'Your confirmed contributions will appear here.',
                action: ShehnatButton(
                  label: 'Explore opportunities',
                  onPressed: () => c.go('/shipments'),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (json.hasMore)
                    const ShehnatCallout(
                      message: 'Showing your latest 100 positions. Older positions are not included in this list.',
                    ),
                  for (final h in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ShehnatPanel(
                        title: h.name,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Contributed · USD ${_amount(h.contributedCents)}',
                            ),
                            const SizedBox(height: 8),
                            Text('Shipment stage ${h.stage}'),
                            const SizedBox(height: 16),
                            ShehnatButton(
                              label: 'View contribution',
                              onPressed: () => c.push('/portfolio/${h.id}'),
                              variant: ShehnatButtonVariant.secondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
      },
    ),
  );
}

class InvestmentDetailPage extends ConsumerWidget {
  const InvestmentDetailPage({super.key, required this.listingId});
  final String listingId;
  @override
  Widget build(BuildContext c, WidgetRef ref) => JourneyPage(
    id: 'INV-03',
    title: 'Your contribution',
    refresh: () => ref.invalidate(holdingProvider(listingId)),
    child: _AsyncView(
      value: ref.watch(holdingProvider(listingId)),
      retry: () => ref.invalidate(holdingProvider(listingId)),
      builder: (json) {
        final h = json.holding;
        final contributions = json.contributions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(h.name, style: Theme.of(c).textTheme.headlineSmall),
            _gap,
            ShehnatKpiCard(
              label: 'Total contributed',
              value: _amount(h.contributedCents),
              currency: 'USD',
              asOf: h.lastContributionAt,
              source: 'Your recorded contributions',
              signature: true,
            ),
            _gap,
            ShehnatMoneyRow(
              label: 'Recorded refunds',
              amount: _amount(h.refundedCents),
              currency: 'USD',
              asOf: h.lastContributionAt,
              source: 'Your contribution records',
            ),
            Text('Shipment stage ${h.stage}'),
            _gap,
            if (json.hasMore)
              const ShehnatCallout(
                message: 'Showing the latest 100 contribution references. The total above includes all your contributions to this listing.',
              ),
            for (final row in contributions)
              ShehnatPanel(
                title: 'USD ${_amount(row.amountCents)}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.createdAt),
                    SelectableText('Contribution: ${row.id}'),
                    SelectableText('Ledger reference: ${row.journalId}'),
                  ],
                ),
              ),
            _gap,
            const ShehnatCallout(
              message: 'Contributions and refunds are recorded capital movements. This view does not calculate or claim a realised profit or a settlement payout.',
            ),
            _gap,
            ShehnatButton(
              label: 'View listing',
              onPressed: () => c.push('/shipments/$listingId'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        );
      },
    ),
  );
}

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) => JourneyPage(
    id: 'WAL-01',
    title: 'Wallet',
    refresh: () {
      ref.read(walletProvider).add(const ReadRequested());
      ref.invalidate(transactionsProvider);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReadView(
          bloc: ref.watch(walletProvider),
          builder: (w) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatKpiCard(
                label: 'Available wallet balance',
                value: _amount(w.walletBalanceCents),
                currency: w.currency,
                asOf: _today,
                source: 'Internal ledger',
                signature: true,
              ),
              _gap,
              ShehnatMoneyRow(
                label: 'Withdrawal hold',
                amount: _amount(w.withdrawalHoldCents),
                currency: w.currency,
                asOf: _today,
                source: 'Internal ledger',
              ),
              ShehnatMoneyRow(
                label: 'Compliance hold',
                amount: _amount(w.complianceHoldCents),
                currency: w.currency,
                asOf: _today,
                source: 'Internal ledger',
              ),
              if (w.withdrawalRestricted)
                const ShehnatCallout(
                  lead: 'Withdrawals restricted',
                  message: 'Your account currently has a withdrawal restriction. Contact support for details.',
                ),
            ],
          ),
        ),
        _gap,
        const ShehnatCallout(
          message: 'Wallet and escrow balances are internal ledger records. They do not themselves confirm external transfers or custody of actual funds.',
        ),
        _gap,
        Text('Recent wallet activity', style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 16),
        _AsyncView(
          value: ref.watch(transactionsProvider),
          retry: () => ref.invalidate(transactionsProvider),
          builder: (tx) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tx.items.isEmpty)
                const ShehnatEmptyState(title: 'No recorded wallet activity'),
              for (final t in tx.items)
                ShehnatMoneyRow(
                  label: t.kind.replaceAll('_', ' '),
                  amount: _amount(t.amountCents),
                  currency: 'USD',
                  asOf: t.postedAt,
                  source: 'Ledger ${t.id}',
                ),
              if (tx.nextCursor != null)
                const Text(
                  'Showing recent activity. Earlier transactions are not included.',
                ),
            ],
          ),
        ),
        _gap,
        ShehnatButton(
          label: 'Add funds',
          onPressed: () => c.push('/wallet/add'),
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: 'Withdraw',
          onPressed: () => c.push('/wallet/withdraw'),
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}
