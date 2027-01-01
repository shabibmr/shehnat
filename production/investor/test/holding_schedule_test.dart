import 'package:flutter/foundation.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show capture, reveal, start;

void main() {
  testWidgets('a completed trade speaks of what happened, and the delay', (tester) async {
    final f = InvestorFixture()
      ..progressScheduleFields = {
        'stage': 6,
        'originalCycleDays': 45,
        'effectiveCycleDays': 45,
        'schedule': {
          'originalCycleDays': 45,
          'effectiveCycleDays': 45,
          'fundedAt': '2026-10-01T12:00:00Z',
          'revisedExpectedAt': '2026-11-15T12:00:00Z',
          'late': false,
        },
        'shipments': [
          {
            'number': 1,
            'name': 'Consignment 1',
            'plannedStartDays': 0,
            'stage': 6,
            'milestones': [
              {'stage': 6, 'recordedAt': '2026-11-18T12:00:00Z'},
            ],
          },
        ],
      };
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('holding-tab-tracking')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Completed 3 days late'));
    await capture(tester, 'holding-schedule');
    expect(find.text('Completed'), findsOneWidget);
    expect(
      find.text('Completion date · ${formatDateText('2026-11-18T12:00:00Z')}'),
      findsOneWidget,
    );
    expect(find.text('Cycle · 48 days'), findsOneWidget);
    for (final word in ['Expected', 'Est.', 'Revised']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
  });
}
