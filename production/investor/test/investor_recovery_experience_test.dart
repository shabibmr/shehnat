import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main() {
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
      expect(find.text('Try again'), findsOneWidget);
      expect(reads, 2);
    });
  }
}
