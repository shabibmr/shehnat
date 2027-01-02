import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../data/listings_repository.dart';
import '../domain/listings.dart';
import 'bloc/listings_bloc.dart';
import 'bloc/listings_event.dart';
import 'bloc/listings_state.dart';

/// Remounted with a fresh repository for each authenticated session.
class OwnedListingsPage extends StatelessWidget {
  const OwnedListingsPage({super.key, required this.repository, required this.onOpen,
    this.canCreate = false});
  final ListingsRepository repository;
  final ValueChanged<OwnedListing> onOpen;
  final bool canCreate;
  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ObjectKey(repository),
    create: (_) => ListingsBloc(repository)..add(const ListingsRequested()),
    child: _ListingsBody(onOpen: onOpen, canCreate: canCreate),
  );
}

class _ListingsBody extends StatefulWidget {
  const _ListingsBody({required this.onOpen, required this.canCreate});
  final ValueChanged<OwnedListing> onOpen;
  final bool canCreate;
  @override
  State<_ListingsBody> createState() => _ListingsBodyState();
}
class _ListingsBodyState extends State<_ListingsBody> {
  String query = '';
  String? status;

  @override
  Widget build(BuildContext context) => BlocConsumer<ListingsBloc, ListingsState>(
    listener: (context, state) {
      if (state is ListingsReady && state.created != null) widget.onOpen(state.created!);
    },
    builder: (context, state) {
      final bloc = context.read<ListingsBloc>();
      if (state is ListingsLoading || state is ListingsCreating) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state is ListingsFailure) {
        return Center(child: ShehnatEmptyState(
          title: state.uncertainCreate ? 'Draft outcome not confirmed' : 'Listings unavailable',
          body: state.uncertainCreate
              ? 'Refresh and inspect your listings before attempting to create another draft.'
              : 'Refresh to load your current listings.',
          action: ShehnatButton(label: 'Refresh', onPressed: () => bloc.add(const ListingsRequested())),
        ));
      }
      final ready=state as ListingsReady;
      final snapshot=ready.snapshot;
      final selected = snapshot.statusCounts.containsKey(status) ? status : null;
      final items = snapshot.filter(query: query, status: selected);
      return ListView(padding: const EdgeInsets.all(ShehnatSpace.space2), children: [
        const ShehnatDocHeader(title: 'My listings', eyebrow: 'DEAL BROKER'),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: 'Listing summary', child: Wrap(
          spacing: ShehnatSpace.space1, runSpacing: ShehnatSpace.space1,
          children: [
            for (final entry in snapshot.statusCounts.entries)
              Text('${entry.key.replaceAll('_', ' ')}: ${entry.value}'),
            if (snapshot.listings.isEmpty) const Text('No listings'),
          ],
        )),
        if (snapshot.mayBeTruncated) ...[
          const SizedBox(height: ShehnatSpace.space1),
          const ShehnatCallout(message: 'Showing the latest 100 listings. Counts and filters apply only to these records.'),
        ],
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatTextField(label: 'Search listing name or reference', onChanged: (value) => setState(() => query = value)),
        const SizedBox(height: ShehnatSpace.space1),
        Wrap(spacing: ShehnatSpace.space1, runSpacing: ShehnatSpace.space1, children: [
          ChoiceChip(label: const Text('All'), selected: selected == null,
            onSelected: (_) => setState(() => status = null)),
          for (final value in snapshot.statusCounts.keys)
            ChoiceChip(label: Text(value.replaceAll('_', ' ')), selected: selected == value,
              onSelected: (_) => setState(() => status = value)),
        ]),
        const SizedBox(height: ShehnatSpace.space2),
        if (ready.recoveryRequired) ...[
          const ShehnatCallout(message:'A previous creation could have succeeded. Inspect candidate drafts; no candidate is automatically attributed to that request.'),
          for(final candidate in ready.recoveryCandidates) ShehnatButton(label:'Inspect ${candidate.reference}',variant:ShehnatButtonVariant.secondary,onPressed:()=>widget.onOpen(candidate)),
          ShehnatButton(label:'I reviewed existing drafts',variant:ShehnatButtonVariant.secondary,onPressed:()=>bloc.add(const ListingRecoveryAcknowledged())),
        ],
        if (widget.canCreate && ready.canCreate && !ready.recoveryRequired) ShehnatButton(label: 'Create listing draft',
          onPressed: () => bloc.add(const ListingDraftRequested())),
        ShehnatButton(label: 'Refresh', variant: ShehnatButtonVariant.secondary,
          onPressed: () => bloc.add(const ListingsRequested())),
        const SizedBox(height: ShehnatSpace.space2),
        if (items.isEmpty) const ShehnatEmptyState(title: 'No matching listings'),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: ShehnatSpace.space2),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ShehnatTokens.of(context).surface,
                border: Border.all(color: BrokerLedgerColors.line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.reference,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: ShehnatTokens.of(context).inkMuted,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                        ),
                      ),
                      ListingStatusLabel(status: item.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (item.targetCents != null) ...[
                    const SizedBox(height: ShehnatSpace.space1),
                    BrokerKvRow(
                      label: 'Funding target',
                      value: 'USD ${formatListingCents(item.targetCents)}',
                      showDivider: false,
                    ),
                  ],
                  const SizedBox(height: ShehnatSpace.space2),
                  ShehnatButton(
                    label: item.canEdit ? 'Edit draft' : 'View listing',
                    variant: ShehnatButtonVariant.secondary,
                    onPressed: () => widget.onOpen(item),
                  ),
                ],
              ),
            ),
          ),
      ]);
    },
  );
}

class ListingStatusLabel extends StatelessWidget {
  const ListingStatusLabel({super.key, required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final shared = switch (status) {
      'draft' => ShehnatStatus.draft,
      'in_review' => ShehnatStatus.inReview,
      'approved' => ShehnatStatus.approved,
      'cancelled' => ShehnatStatus.cancelled,
      'completed' => ShehnatStatus.completed,
      _ => null,
    };
    // Never rename 'live' as funded, or 'returned' as failed.
    return shared != null ? ShehnatStatusChip(status: shared) :
        Text(status.replaceAll('_', ' '), style: Theme.of(context).textTheme.labelLarge);
  }
}
