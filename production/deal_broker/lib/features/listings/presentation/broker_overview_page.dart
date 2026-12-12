import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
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
      return ListView(padding: const EdgeInsets.all(ShehnatSpace.space2), children: [
        const ShehnatDocHeader(title: 'Overview', eyebrow: 'DEAL BROKER'),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: 'Broker profile', child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (manager is Map && manager['trading_name'] is String) Text(manager['trading_name'] as String),
            Text('Role: ${profile['role'] ?? 'Unavailable'}'),
            if(manager is Map) Text('Approved exposure limit: ${approvedExposureUsd(manager['exposure_limit']) ?? 'Unavailable'}'),
            const SizedBox(height: ShehnatSpace.space1),
            const ShehnatCallout(message: 'Available and used exposure require a server-authoritative balance. They are not calculated from listing totals.'),
          ],
        )),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatKpiCard(label:'Loaded listings',value:listings.listings.length.toString(),currency:'',asOf:listings.loadedAt.toUtc().toIso8601String(),source:listings.mayBeTruncated?'Latest 100 only':'Owned listings'),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: 'Listings', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(listings.mayBeTruncated ? 'Latest 100 listings' : '${listings.listings.length} listings'),
          for (final e in listings.statusCounts.entries) Text('${e.key.replaceAll('_', ' ')}: ${e.value}'),
          const SizedBox(height: ShehnatSpace.space2),
          ShehnatButton(label: 'My listings', onPressed: widget.onListings),
        ])),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title:'Actions to review',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final l in listings.listings.where((v)=>const {'draft','returned','approved'}.contains(v.status)))Text('${l.reference} · ${l.status}'),
          const ShehnatCallout(message:'Listing status is an indicator only. Confirm current deadlines and actionable permissions on the detail workflow.'),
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
