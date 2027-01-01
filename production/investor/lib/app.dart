import 'package:shehnat_investor/models/records.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'theme/shehnat_theme.dart';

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
import 'features/settings/presentation/investor_preferences_cubit.dart';
import 'demo/demo_controls.dart';
import 'demo/demo_app.dart';
import 'demo/demo_tag.dart';
import 'demo/demo_stores.dart';
import 'features/notifications/presentation/notification_prompt.dart';
import 'features/notifications/service/notification_coordinator.dart';
import 'features/documents/pick_file.dart';
import 'features/withdrawal/data/withdrawal_data.dart';
import 'participation/data.dart';
import 'participation/submission.dart';
import 'router/app_router.dart';
import 'session/token_store.dart';
import 'widgets/keyboard_focus.dart';

class ShehnatInvestorApp extends StatefulWidget {
  const ShehnatInvestorApp({
    super.key,
    this.sessionRepository,
    this.pendingStore = const SecurePendingStore(),
    this.createClient,
    this.withdrawalStore,
    this.pickFile,
    this.demo,
    this.liveChanges,
    this.builder,
    this.notifications,
  });

  final SessionRepository? sessionRepository;
  final PendingStore pendingStore;
  final ApiClient Function(String? token)? createClient;
  final WithdrawalStore? withdrawalStore;
  final PickFile? pickFile;
  final DemoControls? demo;

  /// Data that moved without a user command; true when wallet records moved.
  final Stream<bool>? liveChanges;
  final TransitionBuilder? builder;

  /// Absent in tests and in Demo Mode.
  final NotificationCoordinator? notifications;

  @override
  State<ShehnatInvestorApp> createState() => _AppState();
}

class _AppState extends State<ShehnatInvestorApp> with WidgetsBindingObserver {
  late final SessionRepository _repository;
  DemoSettings? _demoSettings;
  late final InvestorPreferencesCubit _preferences;
  bool _ownsPreferences = false;
  bool _demoActive = false;
  int _demoRun = 0;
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
  StreamSubscription<bool>? _liveSubscription;
  // UI freshness only: backend authorization remains mandatory on every command.
  static const _accessRefreshInterval = Duration(minutes: 1);

  @override
  void initState() {
    super.initState();
    _demoSettings = widget.demo == null ? context.read<DemoSettings?>() : null;
    final inheritedPrefs = context.read<InvestorPreferencesCubit?>();
    _ownsPreferences = inheritedPrefs == null;
    _preferences =
        inheritedPrefs ?? InvestorPreferencesCubit(_demoSettings?.prefs);
    _repository =
        widget.sessionRepository ??
        (devTokenEnabled
            ? ApiSessionRepository(
                baseUrl: apiBaseUrl,
                tokenStore: SecureTokenStore(),
              )
            : const UnconfiguredSessionRepository());
    _auth = AuthBloc(
      _repository,
      beforeSignOut: widget.notifications?.beforeSignOut,
    );
    _replaceScope(null, null);
    // Update dependencies before notifying the router of a session change.
    _subscription = _auth.stream.listen(_onAuth);
    _router = InvestorRouter(
      _auth,
      access: () => _access.state,
      entryLocation: _repository is GoogleSessionRepository ? '/login' : '/welcome',
    );
    _listenAccess();
    widget.notifications?.attach(_openFromNotification);
    _liveSubscription = widget.liveChanges?.listen(
      (account) => _financial.refreshLive(account: account),
    );
    WidgetsBinding.instance.addObserver(this);
    _auth.add(const AuthRestoreRequested());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAccess();
      _scheduleAccessRefresh();
      final notifications = widget.notifications;
      if (notifications != null) {
        unawaited(notifications.refresh());
        unawaited(notifications.checkInbox(show: false));
      }
    } else {
      _accessRefreshTimer?.cancel();
      _accessRefreshTimer = null;
    }
  }

  void _refreshAccess() {
    final session = _session;
    if (!_demoActive &&
        session != null &&
        _auth.isCurrentSession(session) &&
        !_access.isClosed) {
      _access.add(const AccessRefreshRequested());
    }
  }

  void _scheduleAccessRefresh() {
    _accessRefreshTimer?.cancel();
    _accessRefreshTimer = null;
    final session = _session;
    if (_demoActive ||
        session == null ||
        !_auth.isCurrentSession(session) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _accessRefreshTimer = Timer.periodic(_accessRefreshInterval, (_) {
      if (mounted &&
          identical(_session, session) &&
          _auth.isCurrentSession(session) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          _access.state is! AccessLoading) {
        _refreshAccess();
        unawaited(widget.notifications?.checkInbox());
      }
    });
  }

  // After the frame, so the router has seen the new session first.
  void _openFromNotification(String path) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _router.router.go(path);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _syncNotifications() {
    final notifications = widget.notifications;
    if (notifications == null) return;
    final session = _session;
    if (session == null) {
      unawaited(notifications.sessionEnded());
    } else if (_demoActive) {
      notifications.pause();
    } else {
      unawaited(notifications.sessionStarted(session.accountId, _api.api));
    }
  }

  void _replaceScope(
    String? token,
    String? account, [
    SessionAccount? session,
  ]) {
    _token = token;
    _account = account;
    _session = session;
    final repository = _repository;
    _api = ApiSessionScope(
      baseUrl: apiBaseUrl,
      token: token,
      createClient: widget.createClient,
      isCurrent: () =>
          !_demoActive &&
          (session == null
              ? _auth.state is! AuthAuthenticated
              : _auth.isCurrentSession(session)),
      onSessionRejected: session == null
          ? null
          : () {
              if (!_auth.isClosed) _auth.add(AuthSessionRevoked(session));
            },
      tokenProvider: repository is GoogleSessionRepository && session != null
          ? () => repository.freshCredential(session)
          : null,
    );
    _financial = FinancialScope(
      InvestorReadRepository(_api.api),
      widget.pendingStore,
    );
    final api = _api;
    _access = AccessBloc(
      AccessRepository(api.api, account ?? '').load,
      isCurrent: () =>
          !_demoActive &&
          identical(_api, api) &&
          session != null &&
          _auth.isCurrentSession(session),
    );
    if (session != null && !_demoActive) {
      _access.add(const AccessRefreshRequested());
    }
  }

  void _listenAccess() {
    _accessSubscription = _access.stream.listen((_) => _router.refreshAccess());
  }

  void _onAuth(AuthState state) {
    final token = state is AuthAuthenticated ? state.account.credential : null;
    final account = state is AuthAuthenticated ? state.account.accountId : null;
    final session = state is AuthAuthenticated ? state.account : null;
    if (token == _token && account == _account && identical(session, _session)) {
      return;
    }
    final settings = _demoSettings;
    final previous = _account;
    final active =
        settings != null &&
        account != null &&
        settings.prefs.getBool('${demoPrefixFor(account)}active') == true;
    if (settings != null && previous != null && previous != account) {
      unawaited(
        settings.prefs.setBool('${demoPrefixFor(previous)}active', false),
      );
    }
    _renewScope(token, account, session, active: active);
  }

  void _renewScope(
    String? token,
    String? account,
    SessionAccount? session, {
    required bool active,
  }) {
    final oldApi = _api;
    final oldFinancial = _financial;
    final oldAccess = _access;
    unawaited(_accessSubscription?.cancel());
    setState(() {
      _demoActive = active;
      _replaceScope(token, account, session);
    });
    _listenAccess();
    _scheduleAccessRefresh();
    // A restore in progress is not a sign-out.
    if (session != null || _auth.state is! AuthLoading) _syncNotifications();
    unawaited(oldAccess.close());
    oldApi.close();
    unawaited(oldFinancial.close());
  }

  Future<void> _switchDemo(bool active) async {
    final settings = _demoSettings;
    final session = _session;
    if (settings == null || session == null || !_auth.isCurrentSession(session)) {
      return;
    }
    final prefix = demoPrefixFor(session.accountId);
    await settings.prefs.setBool('${prefix}active', active);
    if (active) await settings.prefs.setBool('${prefix}invited', true);
    if (!mounted || !_auth.isCurrentSession(session)) {
      await settings.prefs.setBool('${prefix}active', false);
      return;
    }
    _renewScope(session.credential, session.accountId, session, active: active);
    if (!active) _router.router.go('/home');
  }

  /// The signed-in user's own details for the demo; null if unreadable.
  Future<Map<String, dynamic>?> _loadDemoUser(SessionAccount session) async {
    final repository = _repository;
    final scope = ApiSessionScope(
      baseUrl: apiBaseUrl,
      token: session.credential,
      createClient: widget.createClient,
      isCurrent: () => _auth.isCurrentSession(session),
      tokenProvider: repository is GoogleSessionRepository
          ? () => repository.freshCredential(session)
          : null,
    );
    Future<Map<String, dynamic>?> optional(Future<Map<String, dynamic>> read) =>
        read.then<Map<String, dynamic>?>(
          (value) => value,
          onError: (Object _) => null,
        );
    try {
      final api = scope.api;
      final party = await api.party();
      Party.fromJson(party);
      final profile = await optional(api.kycProfile());
      final countries = await optional(api.countries());
      final own = {profile?['nationalityId'], profile?['residenceId']};
      return {
        'party': party,
        'profile': ?profile,
        'countries': {
          for (final item in (countries?['items'] as List? ?? const []))
            if (item is Map && own.contains(item['id']))
              item['id'] as String: item['name'] as String,
        },
      };
    } on Object {
      return null;
    } finally {
      scope.close();
    }
  }

  Future<void> _resetDemo() async {
    final settings = _demoSettings;
    final session = _session;
    if (settings == null || session == null || !_auth.isCurrentSession(session)) {
      return;
    }
    final prefix = demoPrefixFor(session.accountId);
    for (final key in settings.prefs.getKeys().toList()) {
      if (key.startsWith(prefix) &&
          key != '${prefix}active' &&
          key != '${prefix}invited') {
        await settings.prefs.remove(key);
      }
    }
    if (mounted && _auth.isCurrentSession(session)) setState(() => _demoRun++);
  }

  void _signOutDemo() {
    final settings = _demoSettings;
    final session = _session;
    if (settings != null && session != null) {
      unawaited(
        settings.prefs.setBool(
          '${demoPrefixFor(session.accountId)}active',
          false,
        ),
      );
    }
    _auth.add(const AuthSignOutRequested());
  }

  @override
  void dispose() {
    _accessRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription.cancel());
    unawaited(_liveSubscription?.cancel());
    unawaited(_accessSubscription?.cancel());
    unawaited(_access.close());
    _router.dispose();
    _api.close();
    unawaited(_financial.close());
    unawaited(_auth.close());
    if (_ownsPreferences) unawaited(_preferences.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _demoSettings;
    final session = _session;
    final signedIn = session != null && _auth.isCurrentSession(session);
    if (_demoActive && settings != null && session != null && signedIn) {
      return BlocProvider<InvestorPreferencesCubit>.value(
        value: _preferences,
        child: DemoApp(
          key: ValueKey((session.accountId, _demoRun)),
          prefs: settings.prefs,
          clock: settings.clock,
          prefix: demoPrefixFor(session.accountId),
          loadUser: () => _loadDemoUser(session),
          controls: DemoControls(
            exit: () => _switchDemo(false),
            reset: _resetDemo,
            signOut: _signOutDemo,
          ),
        ),
      );
    }
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<SessionRepository>.value(value: _repository),
        RepositoryProvider<PendingStore>.value(value: widget.pendingStore),
        RepositoryProvider<InvestorApi>.value(value: _api.api),
        RepositoryProvider<FinancialScope>.value(value: _financial),
        RepositoryProvider<InvestorRouter>.value(value: _router),
        if (widget.withdrawalStore case final store?)
          RepositoryProvider<WithdrawalStore>.value(value: store),
        if (widget.pickFile case final pick?)
          RepositoryProvider<PickFile>.value(value: pick),
        if (settings != null && session != null && signedIn)
          RepositoryProvider<DemoEntry>.value(
            value: DemoEntry(
              () => _switchDemo(true),
              showInvitation:
                  settings.prefs.getBool(
                    '${demoPrefixFor(session.accountId)}invited',
                  ) !=
                  true,
            ),
          ),
        if (widget.demo case final demo?)
          RepositoryProvider<DemoControls>.value(value: demo),
        if (widget.notifications case final notifications?)
          RepositoryProvider<NotificationCoordinator>.value(
            value: notifications,
          ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: _auth),
          BlocProvider<AccessBloc>.value(value: _access),
          BlocProvider<InvestorPreferencesCubit>.value(value: _preferences),
        ],
        child: BlocBuilder<InvestorPreferencesCubit, InvestorPreferences>(
          builder: (context, prefs) => MaterialApp.router(
            title: InvestorStrings.brandTitle, // Same as web/index.html.
            localizationsDelegates: const [InvestorStrings.delegate],
            supportedLocales: const [Locale('en')],
            theme: investorTheme(),
            darkTheme: investorDarkTheme(),
            themeMode: prefs.themeMode,
            debugShowCheckedModeBanner: false,
            routerConfig: _router.router,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              var body = widget.builder?.call(context, child) ?? child!;
              if (widget.demo != null) body = DemoTagged(child: body);
              if (widget.notifications case final notifications?) {
                body = NotificationPrompt(
                  notifications: notifications,
                  child: body,
                );
              }
              body = KeyboardFocusFrame(child: body);
              return media.size.width >= 360
                  ? body
                  : MediaQuery(
                      data: media.copyWith(
                        textScaler: TextScaler.linear(
                          media.textScaler.scale(14) / 14 * .9,
                        ),
                      ),
                      child: body,
                    );
            },
          ),
        ),
      ),
    );
  }
}
