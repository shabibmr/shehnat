import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart' show RepositoryProvider;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

import 'demo_backend.dart';
import 'demo_controls.dart';
import 'demo_engine.dart';
import 'demo_stores.dart';

/// Chooses between the real app and the demo. The choice is saved, so a
/// refresh stays in the demo without starting Firebase.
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
  late bool _active = widget.prefs.getBool(demoActiveKey) ?? false;
  int _run = 0;

  Future<void> _setActive(bool active) async {
    await widget.prefs.setBool(demoActiveKey, active);
    if (mounted) setState(() => _active = active);
  }

  Future<void> _reset() async {
    for (final key in widget.prefs.getKeys().toList()) {
      if (key.startsWith(demoKeyPrefix) && key != demoActiveKey) {
        await widget.prefs.remove(key);
      }
    }
    // A new key discards every screen and cached read of the old data.
    if (mounted) setState(() => _run++);
  }

  @override
  Widget build(BuildContext context) => _active
      ? DemoApp(
          key: ValueKey(_run),
          prefs: widget.prefs,
          clock: widget.clock ?? DateTime.now,
          controls: DemoControls(exit: () => _setActive(false), reset: _reset),
        )
      : RepositoryProvider<DemoEntry>.value(
          value: DemoEntry(() => _setActive(true)),
          child: Builder(builder: widget.real),
        );
}

/// The real Investor screens over the demo engine.
class DemoApp extends StatefulWidget {
  const DemoApp({
    super.key,
    required this.prefs,
    required this.clock,
    required this.controls,
  });

  final SharedPreferences prefs;
  final DateTime Function() clock;
  final DemoControls controls;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  late final DemoEngine _engine =
      DemoEngine.restore(widget.prefs.getString(demoStateKey)) ??
      DemoEngine.fresh(widget.clock());
  late final _backend = DemoBackend(
    () => _engine,
    clock: widget.clock,
    onCommand: _save,
  );
  final _changes = StreamController<bool>.broadcast();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _engine.advance(widget.clock());
    _save();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final changes = _engine.advance(widget.clock());
      if (!changes.any) return;
      _save();
      _changes.add(changes.account);
    });
  }

  void _save() =>
      unawaited(widget.prefs.setString(demoStateKey, _engine.encode()));

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_changes.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ShehnatInvestorApp(
    sessionRepository: const DemoSessionRepository(),
    pendingStore: DemoPendingStore(widget.prefs),
    withdrawalStore: DemoWithdrawalStore(widget.prefs),
    pickFile: demoPickFile,
    createClient: (token) => ApiClient(
      baseUrl: 'https://demo.invalid',
      token: token,
      httpClient: _backend,
    ),
    demo: widget.controls,
    liveChanges: _changes.stream,
    builder: (context, child) => Column(
      children: [
        Material(
          color: ShehnatColors.deepEmerald,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  InvestorStrings.of(context).demoBanner,
                  key: const Key('demo-banner'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: ShehnatColors.ivory),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child!,
          ),
        ),
      ],
    ),
  );
}
