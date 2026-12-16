import 'dart:async';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/l10n/experience_copy.dart';

void main() {
  test('local recorded stage formatting remains exact', () {
    expect(ExperienceCopy.recordedStages([1,3,5]), 'Recorded shipment stages: 1, 3, 5');
  });

  testWidgets('reduced motion loading still announces pending without animation', (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
      home: Builder(builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: const Scaffold(body: InvestorLoading(showLabel: false)),
      )),
    ));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('Loading'), findsOneWidget);
  });

  for (final error in <Object>[
    const SessionRevoked(),
    ApiException(403, 'request_failed'),
    ApiException(409, 'portfolio_version_conflict'),
    const FormatException('invalid snapshot'),
  ]) {
    testWidgets('quiet invalidation removes rendered value: $error', (tester) async {
      var reads = 0;
      final refresh = Completer<String>();
      final bloc = ReadBloc<String>(() async {
        reads++;
        if (reads == 1) return 'Previous recorded value';
        return refresh.future;
      });
      addTearDown(bloc.close);
      await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
        home: Scaffold(body: InvestorReadView<String>(
          bloc: bloc, builder: (value) => Text(value),
        )),
      ));
      bloc.add(const ReadRequested());
      await tester.pumpAndSettle();
      expect(find.text('Previous recorded value'), findsOneWidget);
      bloc.add(const ReadRequested(silent: true));
      await tester.pump();
      expect(find.text('Previous recorded value'), findsOneWidget);
      refresh.completeError(error);
      await tester.pumpAndSettle();
      expect(find.text('Previous recorded value'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(reads, 2);
    });
  }

  testWidgets('transient quiet interruption retains rendered read only', (tester) async {
    var reads = 0;
    final refresh = Completer<String>();
    final bloc = ReadBloc<String>(() async {
      reads++;
      if (reads == 1) return 'Previous recorded value';
      return refresh.future;
    });
    addTearDown(bloc.close);
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
      home: Scaffold(body: InvestorReadView<String>(
        bloc: bloc, builder: (value) => Text(value),
      )),
    ));
    bloc.add(const ReadRequested());
    await tester.pumpAndSettle();
    bloc.add(const ReadRequested(silent: true));
    await tester.pump();
    refresh.completeError(TimeoutException('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Previous recorded value'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(reads, 2);
  });

  testWidgets('read-only recovery clears failed data and retries only the read', (tester) async {
    var reads = 0;
    final first = Completer<String>();
    final second = Completer<String>();
    final bloc = ReadBloc<String>(() {
      reads++;
      return reads == 1 ? first.future : second.future;
    });
    addTearDown(bloc.close);
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
      home: Scaffold(body: InvestorReadView<String>(bloc: bloc, builder: (value) => Text(value))),
    ));
    bloc.add(const ReadRequested());
    await tester.pump();
    first.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(reads, 1);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    second.complete('Fresh recorded value');
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text('Fresh recorded value'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });
}
