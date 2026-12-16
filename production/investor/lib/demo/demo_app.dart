import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart' show RepositoryProvider;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';

import 'demo_backend.dart';
import 'demo_controls.dart';
import 'demo_engine.dart';
import 'demo_stores.dart';

/// Supplies local demo configuration to the authenticated Investor app.
class DemoRoot extends StatefulWidget {
  const DemoRoot({
    super.key,
    required this.prefs,
    required this.real,
    this.clock,
  });

  final SharedPreferences prefs;
  final WidgetBuilder real;
  final DateTime Function()? clock;

  @override
  State<DemoRoot> createState() => _DemoRootState();
}

class _DemoRootState extends State<DemoRoot> {
  @override
  Widget build(BuildContext context) => RepositoryProvider<DemoSettings>.value(
    value: DemoSettings(widget.prefs, widget.clock ?? DateTime.now),
    child: Builder(builder: widget.real),
  );
}

class DemoSettings {
  const DemoSettings(this.prefs, this.clock);
  final SharedPreferences prefs;
  final DateTime Function() clock;
}

/// The real Investor screens over the demo engine.
class DemoApp extends StatefulWidget {
  const DemoApp({
    super.key,
    required this.prefs,
    required this.clock,
    required this.controls,
    this.prefix = demoKeyPrefix,
    this.loadUser,
  });

  /// Reads the signed-in user's details; null keeps what was saved before.
  final Future<Map<String, dynamic>?> Function()? loadUser;

  final SharedPreferences prefs;
  final DateTime Function() clock;
  final DemoControls controls;
  final String prefix;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  late final DemoEngine _engine =
      DemoEngine.restore(widget.prefs.getString('${widget.prefix}state')) ??
      DemoEngine.fresh(widget.clock());
  late final _backend = DemoBackend(
    () => _engine,
    clock: widget.clock,
    onCommand: _save,
  );
  final _changes = StreamController<bool>.broadcast();
  Timer? _timer;
  late bool _ready = widget.loadUser == null;

  Future<void> _personalise() async {
    final user = await widget.loadUser!();
    if (!mounted) return;
    if (user != null) {
      _engine.personalise(user);
      _save();
    }
    setState(() => _ready = true);
  }

  @override
  void initState() {
    super.initState();
    _engine.advance(widget.clock());
    _save();
    if (widget.loadUser != null) unawaited(_personalise());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final changes = _engine.advance(widget.clock());
      if (!changes.any) return;
      _save();
      _changes.add(changes.account);
    });
  }

  void _save() => unawaited(
    widget.prefs.setString('${widget.prefix}state', _engine.encode()),
  );

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_changes.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !_ready
      ? const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: Center(child: CircularProgressIndicator()),
        )
      : ShehnatInvestorApp(
          sessionRepository: const DemoSessionRepository(),
          pendingStore: DemoPendingStore(widget.prefs, prefix: widget.prefix),
          withdrawalStore: DemoWithdrawalStore(
            widget.prefs,
            prefix: widget.prefix,
          ),
          pickFile: demoPickFile,
          createClient: (token) => ApiClient(
            baseUrl: 'https://demo.invalid',
            token: token,
            httpClient: _backend,
          ),
          demo: widget.controls,
          liveChanges: _changes.stream,
        );
}
