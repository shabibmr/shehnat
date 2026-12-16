import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';


Future<void> open(
  WidgetTester tester,
  List<bool> out, {
  bool destructive = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => out.add(
            await showShehnatConfirmation(
              context,
              title: 'Review request',
              summary: 'USD 5.00 to Bank',
              cancelLabel: 'Back',
              confirmLabel: 'Confirm',
              destructive: destructive,
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Enter activates the safe action, not the confirmation', (
    tester,
  ) async {
    final out = <bool>[];
    await open(tester, out);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(out, [false]);
  });

  testWidgets('only an explicit confirm returns true', (tester) async {
    final out = <bool>[];
    await open(tester, out);
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();
    expect(out, [true]);
  });

  testWidgets('dismissing the barrier is a refusal', (tester) async {
    final out = <bool>[];
    await open(tester, out);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(out, [false]);
  });

  testWidgets('title is a heading and destructive confirm uses error colour', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await open(tester, <bool>[], destructive: true);
      expect(
        tester.getSemantics(find.text('Review request')),
        matchesSemantics(label: 'Review request', isHeader: true),
      );
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Confirm'),
      );
      final context = tester.element(
        find.widgetWithText(FilledButton, 'Confirm'),
      );
      expect(
        button.style?.backgroundColor?.resolve({}),
        Theme.of(context).colorScheme.error,
      );
    } finally {
      handle.dispose();
    }
  });
}
