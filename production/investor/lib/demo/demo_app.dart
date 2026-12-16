import 'package:shehnat_investor/l10n/experience_copy.dart';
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
import 'demo_learning.dart';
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
  });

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
  bool _showJourney = false;
  final _journeyRevision = ValueNotifier<int>(0);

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

  void _save() {
    unawaited(widget.prefs.setString('${widget.prefix}state', _engine.encode()));
    if (mounted) _journeyRevision.value++;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _journeyRevision.dispose();
    unawaited(_changes.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ShehnatInvestorApp(
    sessionRepository: const DemoSessionRepository(),
    pendingStore: DemoPendingStore(widget.prefs, prefix: widget.prefix),
    withdrawalStore: DemoWithdrawalStore(widget.prefs, prefix: widget.prefix),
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
                child: Column(
                  children: [
                    Text(
                      InvestorStrings.of(context).demoBanner,
                      key: const Key('demo-banner'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: ShehnatColors.ivory),
                    ),
                    Wrap(alignment: WrapAlignment.center, children: [
                      TextButton(
                        key: const Key('demo-first-trade'),
                        style: TextButton.styleFrom(foregroundColor: ShehnatColors.ivory),
                        onPressed: () => setState(() => _showJourney = !_showJourney),
                        child: Text(_showJourney ? ExperienceCopy.closePractice : ExperienceCopy.firstTrade),
                      ),
                      TextButton(
                        key: const Key('demo-exit-always'),
                        style: TextButton.styleFrom(foregroundColor: ShehnatColors.ivory),
                        onPressed: () { widget.controls.exit(); },
                        child: Text(InvestorStrings.of(context).exitDemo),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: Stack(fit: StackFit.expand, children: [
              ExcludeSemantics(excluding: _showJourney, child: ExcludeFocus(
                excluding: _showJourney,
                child: IgnorePointer(ignoring: _showJourney, child: child!),
              )),
              if (_showJourney)
                Material(child: SafeArea(child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ValueListenableBuilder<int>(
                    valueListenable: _journeyRevision,
                    builder: (context, _, __) => DemoLearningPanel(
                      snapshot: DemoJourneySnapshot.read(_engine),
                    ),
                  ),
                ))),
            ]),
          ),
        ),
      ],
    ),
  );
}
