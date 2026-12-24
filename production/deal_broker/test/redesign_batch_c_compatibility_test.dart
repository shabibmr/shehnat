import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Public-barrel consumer coverage from the Deal Broker dependency graph.
/// No app/service writes; the confirmation callback is a local test counter.
void main() {
  for (final (width, direction, mint) in [
    (390.0, TextDirection.ltr, false),
    (1200.0, TextDirection.rtl, true),
  ]) {
    testWidgets(
      'IR-02.13 Broker document components at $width · $direction',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var confirmations = 0;

        await tester.pumpWidget(MaterialApp(
          theme: shehnatTheme(
            mint: mint, arabic: direction == TextDirection.rtl,
          ),
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Builder(builder: (context) {
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.5),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const ShehnatDocHeader(
                          title: 'Recorded shipment',
                          meta: 'Synthetic revision 1',
                        ),
                        ShehnatPanel(
                          title: 'Review',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const ShehnatMoneyRow(
                                label: 'Recorded expense',
                                amount: '1234.56',
                                currency: 'USD',
                                source: 'Approved record',
                                asOf: '24 Dec 2026',
                              ),
                              const ShehnatCallout(
                                message: 'Independent approval required',
                                tone: ShehnatCalloutTone.attention,
                              ),
                              const ShehnatDataTable(
                                caption: 'Recorded expenses',
                                columns: [
                                  DataColumn(label: Text('Reference')),
                                  DataColumn(label: Text('Amount')),
                                ],
                                rows: [
                                  DataRow(cells: [
                                    DataCell(Text('EXP-01')),
                                    DataCell(Text('1234.56')),
                                  ]),
                                ],
                              ),
                              const ShehnatTimeline(steps: [
                                ShehnatMilestone(
                                  title: 'Evidence recorded',
                                  state: ShehnatStepState.done,
                                ),
                                ShehnatMilestone(
                                  title: 'Independent review',
                                  state: ShehnatStepState.current,
                                ),
                                ShehnatMilestone(
                                  title: 'Completion',
                                  state: ShehnatStepState.upcoming,
                                ),
                              ]),
                              const ShehnatTextField(
                                label: 'Immutable reference',
                                readOnly: true,
                              ),
                              ShehnatButton(
                                label: 'Review record',
                                onPressed: () async {
                                  final confirmed = await showShehnatConfirmation(
                                    context,
                                    title: 'Confirm synthetic review',
                                    summary: 'Independent approval required',
                                    cancelLabel: 'Cancel review',
                                    confirmLabel: 'Confirm review',
                                  );
                                  if (confirmed) confirmations++;
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        final amount = find.text(r'$1234.56');
        expect(amount, findsOneWidget);
        expect(tester.widget<Text>(amount).textDirection, TextDirection.ltr);
        expect(find.text('24 Dec 2026 · Approved record'), findsOneWidget);
        expect(find.text('Synthetic revision 1'), findsOneWidget);
        expect(find.text('EXP-01'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('In progress'), findsOneWidget);
        expect(find.text('Upcoming'), findsOneWidget);
        expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
        final action = find.text('Review record');
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.text('Confirm synthetic review'), findsOneWidget);
        expect(confirmations, 0);
        await tester.tap(find.text('Cancel review'));
        await tester.pumpAndSettle();
        expect(confirmations, 0);

        await tester.tap(action);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm review'));
        await tester.pumpAndSettle();
        expect(confirmations, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
