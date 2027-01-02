import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../data/listings_repository.dart';
import '../domain/listings.dart';
import '../../onboarding/domain/registration.dart';

class BrokerOverviewPage extends StatefulWidget {
  const BrokerOverviewPage({super.key, required this.repository, required this.onListings});
  final ListingsRepository repository;
  final VoidCallback onListings;
  @override
  State<BrokerOverviewPage> createState() => _BrokerOverviewPageState();
}
class _BrokerOverviewPageState extends State<BrokerOverviewPage> {
  late Future<(ListingsSnapshot, ListingJson, ListingJson)> _data;
  Future<(ListingsSnapshot, ListingJson, ListingJson)> _load() async {
    final repo = widget.repository;
    final listings = await repo.load();
    final profile = await repo.profile();
    final apps = await repo.applications();
    return (listings, profile, apps);
  }
  @override
  void initState() { super.initState(); _data = _load(); }
  @override
  void didUpdateWidget(covariant BrokerOverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) _data = _load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    key: ObjectKey(widget.repository), future: _data,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      final data = snapshot.data;
      if (snapshot.hasError || data == null) {
        return Center(child: ShehnatEmptyState(title: 'Overview unavailable',
          action: ShehnatButton(label: 'Retry', onPressed: () => setState(() => _data = _load()))));
      }
      final (listings, profile, applications) = data;
      final manager = profile['profile'];
      final counts = listings.statusCounts;
      final actionListings = listings.listings
          .where((v) => const {'draft', 'returned', 'approved'}.contains(v.status))
          .toList(growable: false);
      final tradingName = manager is Map && manager['trading_name'] is String
          ? manager['trading_name'] as String
          : null;
      final role = profile['role']?.toString() ?? 'Unavailable';
      final exposure = manager is Map
          ? approvedExposureUsd(manager['exposure_limit']) ?? 'Unavailable'
          : 'Unavailable';
      return ListView(padding: const EdgeInsets.all(ShehnatSpace.space2), children: [
        const ShehnatDocHeader(title: 'Overview', eyebrow: 'DEAL BROKER'),
        const SizedBox(height: ShehnatSpace.space2),
        BrokerHeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tradingName ?? 'Deal Broker',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Role: $role',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                        ),
                      ],
                    ),
                  ),
                  BrokerStatusPill(status: role),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Approved exposure limit: $exposure',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: BrokerLedgerColors.goldOnBrand,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listings.mayBeTruncated ? 'Latest 100 only' : 'Owned listings',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ShehnatSpace.space2),
        const ShehnatCallout(message: 'Available and used exposure require a server-authoritative balance. They are not calculated from listing totals.'),
        const SizedBox(height: ShehnatSpace.space2),
        BrokerKpiStrip(
          items: [
            BrokerKpiItem(
              label: 'Loaded listings',
              value: listings.listings.length.toString(),
              subtitle: listings.mayBeTruncated ? 'Latest 100 only' : 'Owned listings',
            ),
            BrokerKpiItem(
              label: 'Live',
              value: (counts['live'] ?? 0).toString(),
              subtitle: 'Active trade offers',
              valueColor: BrokerLedgerColors.brand,
            ),
            BrokerKpiItem(
              label: 'In review',
              value: (counts['in_review'] ?? 0).toString(),
              subtitle: 'Pending staff review',
              valueColor: BrokerLedgerColors.info,
            ),
            BrokerKpiItem(
              label: 'Needs attention',
              value: actionListings.length.toString(),
              subtitle: 'Draft, returned & approved',
              valueColor: BrokerLedgerColors.warning,
            ),
          ],
        ),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: 'Listings', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(listings.mayBeTruncated ? 'Latest 100 listings' : '${listings.listings.length} listings'),
          const SizedBox(height: ShehnatSpace.space1),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in counts.entries)
                BrokerStatusPill(
                  status: e.key,
                  label: '${e.key.replaceAll('_', ' ')}: ${e.value}',
                ),
            ],
          ),
          const SizedBox(height: ShehnatSpace.space2),
          ShehnatButton(label: 'My listings', onPressed: widget.onListings),
        ])),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title:'Actions to review',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for (final l in actionListings) ...[
            Row(
              children: [
                Expanded(child: Text('${l.reference} · ${l.status}')),
                BrokerStatusPill(status: l.status),
              ],
            ),
            const SizedBox(height: 6),
          ],
          const ShehnatCallout(message:'Listing status is an indicator only. Confirm current deadlines and actionable permissions on the detail workflow.'),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatButton(label:'Review listings',variant:ShehnatButtonVariant.secondary,onPressed:widget.onListings),
        ])),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: 'Registration applications', child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final app in (applications['items'] as List? ?? const []))
              if (app is Map && app['application_type'] == 'manager_registration')
                Text('Broker registration: ${app['status'] ?? 'Unavailable'}'),
          ],
        )),
      ]);
    },
  );
}
