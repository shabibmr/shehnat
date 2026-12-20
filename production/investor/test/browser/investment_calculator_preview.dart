// Isolated, read-only browser acceptance fixture. Never a production entry.
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_investor/router/app_router.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  SemanticsBinding.instance.ensureSemantics();
  final now = DateTime.utc(2027, 1, 10, 9);
  final engine = DemoEngine.fresh(now, seed: 123);
  final deal = engine.deals.first;
  // Known synthetic example, matching the calculator regression vectors.
  deal.addAll({
    'name': 'Premium Basmati Rice · Browser fixture',
    'target': 10000000,
    'expectedSale': 12000000,
    'minimum': 10000,
    'managerPct': 20,
    'poolPct': 60,
    'others': 4000000,
    'cycleDays': 90,
  });
  final backend = _ReadOnlyClient(DemoBackend(() => engine, clock: () => now));
  runApp(ShehnatInvestorApp(
    sessionRepository: const DemoSessionRepository(),
    pendingStore: _ReadOnlyPendingStore(),
    demo: DemoControls(exit: () async {}, reset: () async {}),
    createClient: (token) => ApiClient(
      baseUrl: 'https://demo.invalid', token: token, httpClient: backend,
    ),
    builder: (context, child) => _OpenListing(
      id: deal['id'] as String, child: child!,
    ),
  ));
}

class _ReadOnlyClient extends http.BaseClient {
  _ReadOnlyClient(this.backend);
  final DemoBackend backend;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.method != 'GET') {
      throw StateError('Mutation is forbidden in calculator browser fixture');
    }
    return backend.send(request);
  }
}

class _ReadOnlyPendingStore implements PendingStore {
  @override
  Future<PendingContribution?> read(String account, String listing) async => null;
  @override
  Future<void> write(String account, String listing, PendingContribution value) async {
    throw StateError('Mutation is forbidden in calculator browser fixture');
  }
  @override
  Future<void> clear(String account, String listing) async {
    throw StateError('Mutation is forbidden in calculator browser fixture');
  }
}

class _OpenListing extends StatefulWidget {
  const _OpenListing({required this.id, required this.child});
  final String id;
  final Widget child;
  @override
  State<_OpenListing> createState() => _OpenListingState();
}

class _OpenListingState extends State<_OpenListing> {
  bool _opened = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_opened && context.watch<AuthBloc>().state is AuthAuthenticated) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<InvestorRouter>().router.go('/shipments/${widget.id}');
      });
    }
  }
  @override
  Widget build(BuildContext context) => widget.child;
}
