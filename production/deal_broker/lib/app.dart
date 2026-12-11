import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'features/access/domain/access_repository.dart';
import 'features/access/presentation/bloc/access_bloc.dart';
import 'features/access/presentation/bloc/access_event.dart';
import 'features/access/presentation/bloc/access_state.dart';

class DealBrokerApp extends StatefulWidget {
  const DealBrokerApp({super.key, this.repository = const LockedAccessRepository(), this.initialLocation = '/access', this.onSignOut});
  final AccessRepository repository;
  final String initialLocation;
  final VoidCallback? onSignOut;
  @override
  State<DealBrokerApp> createState() => _DealBrokerAppState();
}

class _DealBrokerAppState extends State<DealBrokerApp> {
  late final AccessBloc access;
  late final GoRouter router;
  late final StreamSubscription<AccessState> subscription;
  Locale locale = const Locale('en');
  bool _scopeReplaced = false;

  @override
  void initState() {
    super.initState();
    access = AccessBloc(widget.repository);
    router = GoRouter(
      initialLocation: widget.initialLocation,
      redirect: (context, state) {
        final approved = !_scopeReplaced && access.state is AccessApproved;
        final locked = state.matchedLocation == '/access';
        if (!approved && !locked) return '/access';
        if (approved && locked) return '/overview';
        return null;
      },
      routes: [
        GoRoute(path: '/access', builder: (context, state) => const _AccessPage()),
        for (var i = 0; i < _sections.length; i++)
          GoRoute(path: _sections[i].path, builder: (context, state) => _WorkspacePage(index: i,onSignOut:widget.onSignOut)),
      ],
    );
    subscription = access.stream.listen((_) => router.refresh());
    access.add(const AccessRequested());
  }

  @override
  void didUpdateWidget(covariant DealBrokerApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Repository replacement must use a new app key; otherwise lock old scope.
    if (!identical(oldWidget.repository, widget.repository)) {
      _scopeReplaced = true;
      access.add(const AccessInvalidated());
      router.refresh();
    }
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    router.dispose();
    unawaited(access.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: access,
    child: MaterialApp.router(
      title: 'SHEHNAT',
      theme: shehnatTheme(arabic: locale.languageCode == 'ar'),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        cupertino.GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) => Column(children: [
        Expanded(child: child ?? const SizedBox.shrink()),
        Material(
          child: TextButton(
            onPressed: () => setState(() => locale = Locale(locale.languageCode == 'en' ? 'ar' : 'en')),
            child: Text(locale.languageCode == 'en' ? 'العربية' : 'English'),
          ),
        ),
      ]),
    ),
  );
}

String _label(BuildContext context, String en, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class _AccessPage extends StatelessWidget {
  const _AccessPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SHEHNAT')),
    body: Center(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_label(context, 'Deal Broker access unavailable', 'الوصول إلى وسيط الصفقات غير متاح')),
        Text(_label(context, 'Authentication and approval integration required.', 'يلزم ربط تسجيل الدخول والموافقة.')),
        BlocBuilder<AccessBloc, AccessState>(builder: (context, state) =>
          state is AccessLoading ? const CircularProgressIndicator() :
          FilledButton(onPressed: () => context.read<AccessBloc>().add(const AccessRequested()),
            child: Text(_label(context, 'Retry', 'إعادة المحاولة')))),
      ]),
    )),
  );
}

class _Section {
  const _Section(this.path, this.en, this.ar, this.icon);
  final String path, en, ar;
  final IconData icon;
}
const _sections = [
  _Section('/overview', 'Overview', 'نظرة عامة', Icons.dashboard_outlined),
  _Section('/listings', 'Listings', 'القوائم', Icons.list_alt),
  _Section('/shipments', 'Shipments', 'الشحنات', Icons.local_shipping_outlined),
  _Section('/wallet', 'Wallet', 'المحفظة', Icons.account_balance_wallet_outlined),
];

class _WorkspacePage extends StatelessWidget {
  const _WorkspacePage({required this.index,this.onSignOut});
  final int index;
  final VoidCallback? onSignOut;
  @override
  Widget build(BuildContext context) {
    final section = _sections[index];
    void select(int next) => context.go(_sections[next].path);
    return Scaffold(
      appBar: AppBar(title: Text(_label(context, section.en, section.ar)),actions:[if(onSignOut!=null) TextButton(onPressed:onSignOut,child:Text(_label(context,'Sign out','تسجيل الخروج')))]),
      body: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        final content = Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_label(context, 'Features pending integration', 'الميزات قيد الربط')),
        ));
        if (!wide) {
          return Column(children: [
          Expanded(child: content),
          NavigationBar(selectedIndex: index, onDestinationSelected: select,
            destinations: [for (final s in _sections)
              NavigationDestination(icon: Icon(s.icon), label: _label(context, s.en, s.ar))]),
          ]);
        }
        return Row(children: [
          NavigationRail(selectedIndex: index, onDestinationSelected: select,
            labelType: NavigationRailLabelType.all,
            destinations: [for (final s in _sections)
              NavigationRailDestination(icon: Icon(s.icon), label: Text(_label(context, s.en, s.ar)))]),
          const VerticalDivider(width: 1),
          Expanded(child: content),
        ]);
      }),
    );
  }
}
