import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/participation/data.dart';

Map<String, dynamic> progress({Map<String, dynamic>? extra}) => {
  'listingId': 'listing-1', 'listingVersionId': 'version-1', 'stage': 1,
  'expectedCostCents': '1000', 'expectedSaleCents': '1200',
  'paidExpenseCents': '100', 'receivedSaleCents': '0', 'shipments': [],
  ...?extra,
};

Map<String, dynamic> schedule({bool late = true}) => {
  'originalCycleDays': 30, 'effectiveCycleDays': 45,
  'fundedAt': '2026-10-01T00:00:00+00:00',
  'revisedExpectedAt': '2026-11-15T00:00:00+00:00', 'late': late,
};

void main() {
  test('progress retains authoritative cycles, funding time and lateness', () {
    final p = ListingProgress.fromJson(progress(extra: {
      'originalCycleDays': 30, 'effectiveCycleDays': 45, 'schedule': schedule(),
    }));
    expect(p.originalCycleDays, 30);
    expect(p.effectiveCycleDays, 45);
    expect(p.schedule!.fundedAt, '2026-10-01T00:00:00+00:00');
    expect(p.schedule!.revisedExpectedAt, '2026-11-15T00:00:00+00:00');
    expect(p.schedule!.late, isTrue);
    expect(ListingProgress.fromJson(progress(extra: {'schedule': schedule(late: false)})).schedule!.late, isFalse);
  });

  test('legacy and historical progress remain readable without schedule', () {
    final legacy = ListingProgress.fromJson(progress());
    expect(legacy.schedule, isNull);
    expect(legacy.originalCycleDays, isNull);
    final historic = ListingProgress.fromJson(progress(extra: {
      'originalCycleDays': 30, 'effectiveCycleDays': 45, 'schedule': null,
    }));
    expect(historic.schedule, isNull);
    expect(historic.effectiveCycleDays, 45);
  });

  test('unfunded listing does not acquire a calculated forecast', () {
    final p = ListingProgress.fromJson(progress(extra: {'schedule': {
      ...schedule(late: false), 'fundedAt': null, 'revisedExpectedAt': null,
    }}));
    expect(p.schedule!.fundedAt, isNull);
    expect(p.schedule!.revisedExpectedAt, isNull);
    expect(p.schedule!.late, isFalse);
  });

  test('malformed or inconsistent schedule fails closed', () {
    for (final fields in <Map<String, dynamic>>[
      {'originalCycleDays': -1},
      {'effectiveCycleDays': '45'},
      {'originalCycleDays': 31, 'schedule': schedule()},
      {'schedule': {...schedule(), 'late': 'true'}},
      {'schedule': {...schedule(), 'fundedAt': null}},
      {'schedule': {...schedule(), 'fundedAt': null, 'revisedExpectedAt': null}},
      {'schedule': {...schedule(), 'revisedExpectedAt': 'not-a-date'}},
      {'schedule': {...schedule(), 'revisedExpectedAt': '2026-09-01T00:00:00Z'}},
      {'schedule': {...schedule(), 'revisedExpectedAt': '2026-11-15T00:00:00'}},
    ]) {
      expect(() => ListingProgress.fromJson(progress(extra: fields)), throwsFormatException);
    }
  });
}
