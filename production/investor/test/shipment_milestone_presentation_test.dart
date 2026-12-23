import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/shipment_timeline.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

final _shipment = ShipmentProgress.fromJson({
  'number': 1,
  'name': 'Layout shipment',
  'plannedStartDays': 0,
  'stage': 2,
  'milestones': [
    {'stage': 1, 'recordedAt': '2026-01-02T10:30:00Z'},
    {'stage': 2, 'recordedAt': '2026-01-08T12:00:00Z'},
    {'stage': 3, 'recordedAt': '2026-01-10T09:15:00Z'},
  ],
});

const _long =
    'Customs clearance completed at the destination port after inspection '
    'of every container in the consignment';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(360, 800),
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
  ThemeData? theme,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? investorTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ShipmentMilestoneTimeline(
            shipment: _shipment,
            labelForStage: (stage) => '$stage $_long',
            emptyLabel: 'None',
          ),
        ),
      ),
    ),
  );
}

void main() {
  final connectors = find.byKey(const ValueKey('milestone-connector'));

  for (final (name, size, scale) in [
    ('mobile', const Size(360, 800), 1.0),
    ('mobile at 200% text', const Size(320, 640), 2.0),
    ('tablet', const Size(768, 1024), 1.3),
    ('desktop', const Size(1440, 900), 1.0),
  ]) {
    testWidgets('connectors reach the next event on $name', (tester) async {
      await _pump(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      expect(connectors, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final line = tester.getRect(connectors.at(i));
        final text = tester.getRect(find.textContaining('${i + 1} $_long'));
        final next = tester.getRect(find.textContaining('${i + 2} $_long'));
        expect(line.bottom, greaterThanOrEqualTo(text.bottom));
        expect(line.bottom, moreOrLessEquals(next.top, epsilon: 0.5));
      }
    });
  }

  testWidgets('right-to-left places the marker rail on the right', (
    tester,
  ) async {
    await _pump(tester, direction: TextDirection.rtl);
    expect(tester.takeException(), isNull);
    expect(
      tester.getCenter(connectors.first).dx,
      greaterThan(tester.getRect(find.textContaining('1 $_long')).right),
    );
  });

  testWidgets('dark theme renders with theme colours', (tester) async {
    final theme = ThemeData.dark();
    await _pump(tester, theme: theme);
    expect(tester.takeException(), isNull);
    final current = tester.widget<Text>(find.textContaining('2 $_long'));
    expect(current.style?.color, theme.colorScheme.primary);
  });

  testWidgets('each event is announced once and only one is current', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    final labels = [
      for (var stage = 1; stage <= 3; stage++)
        tester.getSemantics(find.textContaining('$stage $_long')).label,
    ];
    for (var i = 0; i < 3; i++) {
      expect('${i + 1} $_long'.allMatches(labels[i]), hasLength(1));
      expect(labels[i].endsWith(', current stage'), i == 1);
    }
    handle.dispose();
  });
}
