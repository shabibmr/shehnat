import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

class ShehnatInvestorApp extends StatefulWidget {
  const ShehnatInvestorApp({super.key});

  @override
  State<ShehnatInvestorApp> createState() => _ShehnatInvestorAppState();
}

class _ShehnatInvestorAppState extends State<ShehnatInvestorApp> {
  late final SessionBloc _session;
  late final ValueNotifier<int> _refresh;
  late final StreamSubscription<Session> _subscription;
  late final GoRouter _router;
  late final ApiClient _apiClient;

  @override
  void initState() {
    super.initState();
    _session = context.read<SessionBloc>();
    _refresh = ValueNotifier<int>(0);
    _subscription = _session.stream.listen((_) => _refresh.value++);
    _router = createRouter(_session, _refresh);
    _apiClient = ApiClient(baseUrl: apiBaseUrl, tokenProvider: () => _session.state.token);
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    _router.dispose();
    _refresh.dispose();
    _apiClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<InvestorApi>.value(
      value: InvestorApi(_apiClient),
      child: MaterialApp.router(
        title: 'Shehnat',
        theme: shehnatLightTheme(),
        routerConfig: _router,
      ),
    );
  }
}
