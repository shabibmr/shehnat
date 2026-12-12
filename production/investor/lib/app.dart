import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'api/api_client.dart';
import 'features/access/data/access_repository.dart';
import 'features/access/presentation/bloc/access_bloc.dart';
import 'features/access/presentation/bloc/access_event.dart';
import 'features/access/presentation/bloc/access_state.dart';
import 'api/api_session_scope.dart';
import 'config.dart';
import 'l10n/investor_strings.dart';
import 'features/authentication/data/repositories/api_session_repository.dart';
import 'features/authentication/domain/repositories/session_repository.dart';
import 'features/authentication/presentation/bloc/auth_bloc.dart';
import 'features/authentication/presentation/bloc/auth_event.dart';
import 'features/authentication/presentation/bloc/auth_state.dart';
import 'features/investor_data/presentation/financial_scope.dart';
import 'participation/data.dart';
import 'participation/submission.dart';
import 'router/app_router.dart';
import 'session/token_store.dart';

class ShehnatInvestorApp extends StatefulWidget {
  const ShehnatInvestorApp({
    super.key,
    this.sessionRepository,
    this.pendingStore = const SecurePendingStore(),
    this.createClient,
  });

  final SessionRepository? sessionRepository;
  final PendingStore pendingStore;
  final ApiClient Function(String? token)? createClient;

  @override
  State<ShehnatInvestorApp> createState() => _AppState();
}

class _AppState extends State<ShehnatInvestorApp> with WidgetsBindingObserver {
  late final SessionRepository _repository;
  late final AuthBloc _auth;
  late final InvestorRouter _router;
  late final StreamSubscription<AuthState> _subscription;
  late ApiSessionScope _api;
  late FinancialScope _financial;
  late AccessBloc _access;
  StreamSubscription<AccessState>? _accessSubscription;
  String? _token;
  String? _account;
  SessionAccount? _session;
  Timer? _accessRefreshTimer;
  // UI freshness only: backend authorization remains mandatory on every command.
  static const _accessRefreshInterval = Duration(minutes: 1);

  @override
  void initState() {
    super.initState();
    _repository = widget.sessionRepository ??
        (kDebugMode ? ApiSessionRepository(baseUrl: apiBaseUrl, tokenStore: SecureTokenStore()) : const UnconfiguredSessionRepository());
    _auth = AuthBloc(_repository);
    _replaceScope(null, null);
    // Update dependencies before notifying the router of a session change.
    _subscription = _auth.stream.listen(_onAuth);
    _router = InvestorRouter(_auth,access:()=>_access.state);
    _listenAccess();
    WidgetsBinding.instance.addObserver(this);
    _auth.add(const AuthRestoreRequested());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAccess();
      _scheduleAccessRefresh();
    } else {
      _accessRefreshTimer?.cancel();
      _accessRefreshTimer = null;
    }
  }

  void _refreshAccess() {
    final session = _session;
    if (session != null && _auth.isCurrentSession(session) && !_access.isClosed) {
      _access.add(const AccessRefreshRequested());
    }
  }

  void _scheduleAccessRefresh() {
    _accessRefreshTimer?.cancel();
    _accessRefreshTimer = null;
    final session = _session;
    if (session == null || !_auth.isCurrentSession(session) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _accessRefreshTimer = Timer.periodic(_accessRefreshInterval, (_) {
      if (mounted && identical(_session, session) && _auth.isCurrentSession(session) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          _access.state is! AccessLoading) {
        _refreshAccess();
      }
    });
  }

  void _replaceScope(String? token, String? account, [SessionAccount? session]) {
    _token = token;
    _account = account;
    _session = session;
    final repository = _repository;
    _api = ApiSessionScope(
      baseUrl: apiBaseUrl, token: token, createClient: widget.createClient,
      isCurrent: () => session==null ? _auth.state is! AuthAuthenticated :
        _auth.isCurrentSession(session),
      onSessionRejected: session == null ? null : () {
        if (!_auth.isClosed) _auth.add(AuthSessionRevoked(session));
      },
      tokenProvider: repository is GoogleSessionRepository && session != null
          ? () => repository.freshCredential(session) : null,
    );
    _financial = FinancialScope(InvestorReadRepository(_api.api), widget.pendingStore);
    final api=_api;
    _access=AccessBloc(AccessRepository(api.api,account??'').load,
      isCurrent:()=>identical(_api,api)&&session!=null&&_auth.isCurrentSession(session));
    if(session!=null) _access.add(const AccessRefreshRequested());
  }

  void _listenAccess() {
    _accessSubscription=_access.stream.listen((_)=>_router.refreshAccess());
  }

  void _onAuth(AuthState state) {
    final token = state is AuthAuthenticated ? state.account.credential : null;
    final account = state is AuthAuthenticated ? state.account.accountId : null;
    final session = state is AuthAuthenticated ? state.account : null;
    if (token == _token && account == _account && identical(session,_session)) return;
    final oldApi = _api;
    final oldFinancial = _financial;
    final oldAccess = _access;
    unawaited(_accessSubscription?.cancel());
    setState(() => _replaceScope(token, account, state is AuthAuthenticated ? state.account : null));
    _listenAccess();
    _scheduleAccessRefresh();
    unawaited(oldAccess.close());
    oldApi.close();
    unawaited(oldFinancial.close());
  }

  @override
  void dispose() {
    _accessRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription.cancel());
    unawaited(_accessSubscription?.cancel());
    unawaited(_access.close());
    _router.dispose();
    _api.close();
    unawaited(_financial.close());
    unawaited(_auth.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(
    providers: [
      RepositoryProvider<SessionRepository>.value(value: _repository),
      RepositoryProvider<PendingStore>.value(value: widget.pendingStore),
      RepositoryProvider<InvestorApi>.value(value: _api.api),
      RepositoryProvider<FinancialScope>.value(value: _financial),
      RepositoryProvider<InvestorRouter>.value(value: _router),
    ],
    child: BlocProvider<AuthBloc>.value(
      value: _auth,
      child: BlocProvider<AccessBloc>.value(value:_access,child: MaterialApp.router(
        title: 'Shehnat',
        localizationsDelegates: const [InvestorStrings.delegate],
        supportedLocales: const [Locale('en')],
        theme: shehnatTheme(),
        routerConfig: _router.router,
      )),
    ),
  );
}
