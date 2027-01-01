import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/opportunity_stage_timeline.dart';

Map<String, dynamic> _baseListingJson({
  int stage = 2,
  int cycleDays = 60,
  String? tradeStartDate,
  Map<String, dynamic>? estimatedStageDates,
}) => {
  'id': '00000000-0000-0000-0000-000000000001',
  'status': 'live',
  'approved_version_id': '00000000-0000-0000-0000-000000000010',
  'name': 'Fixture Goods',
  'category_id': '00000000-0000-0000-0000-000000000002',
  'origin_country_id': '00000000-0000-0000-0000-000000000003',
  'destination_country_id': '00000000-0000-0000-0000-000000000004',
  'origin_name': 'India',
  'destination_name': 'UAE',
  'funding_target_cents': '100000',
  'expected_sale_cents': '120000',
  'minimum_investment_cents': '10000',
  'manager_capital_pct': '20',
  'investor_profit_pct': '70',
  'cycle_days': cycleDays,
  'stage': stage,
  'raised_cents': '50000',
  'remaining_cents': '50000',
  'financial_rule_code': 'STD',
  'financial_rule_revision': 1,
  'trade_start_date': ?tradeStartDate,
  'estimated_stage_dates': ?estimatedStageDates,
};

ListingProgress _progress({
  int stage = 2,
  String? fundedAt,
  int cycleDays = 60,
  List<Map<String, dynamic>> milestones = const [],
}) => ListingProgress.fromJson({
  'listingId': '00000000-0000-0000-0000-000000000001',
  'stage': stage,
  'expectedCostCents': '100000',
  'expectedSaleCents': '120000',
  'paidExpenseCents': '0',
  'receivedSaleCents': '0',
  'schedule': fundedAt == null
      ? null
      : {
          'originalCycleDays': cycleDays,
          'effectiveCycleDays': cycleDays,
          'fundedAt': fundedAt,
          'revisedExpectedAt': '2027-03-01T00:00:00Z',
          'late': false,
        },
  'shipments': [
    {
      'number': 1,
      'name': 'Shipment 1',
      'plannedStartDays': 0,
      'stage': stage,
      'milestones': milestones,
    },
  ],
});

void main() {
  test('ListingSummary parses valid estimated_stage_dates', () {
    final summary = ListingSummary.fromJson(
      _baseListingJson(
        estimatedStageDates: {'1': '2027-01-10', '6': '2027-03-01'},
      ),
    );
    expect(summary.estimatedStageDates[1], DateTime.utc(2027, 1, 10));
    expect(summary.estimatedStageDates[6], DateTime.utc(2027, 3, 1));
    expect(summary.estimatedStageDates[2], isNull);
  });

  test('ListingSummary rejects invalid estimated_stage_dates', () {
    for (final invalid in [
      {'7': '2027-01-10'},
      {'-1': '2027-01-10'},
      {'1': '10-01-2027'},
      'not-a-map',
    ]) {
      expect(
        () => ListingSummary.fromJson({
          ..._baseListingJson(),
          'estimated_stage_dates': invalid,
        }),
        throwsFormatException,
      );
    }
  });

  test('resolveOpportunityStages enforces priority order and states', () {
    final detail = ListingDetail.fromJson(
      _baseListingJson(
        stage: 2,
        cycleDays: 60,
        tradeStartDate: '2027-01-01',
        estimatedStageDates: {
          '1': '2027-01-05', // overridden by recorded milestone
          '2': '2027-01-15', // broker estimate wins over derived
        },
      ),
    );
    final progress = _progress(
      stage: 2,
      fundedAt: '2027-01-02T00:00:00Z',
      cycleDays: 60,
      milestones: [
        {'stage': 1, 'recordedAt': '2027-01-03T10:00:00Z'},
      ],
    );

    final stages = resolveOpportunityStages(detail, progress);
    expect(stages.length, 7);
    expect(stages[0].state, StageStepState.completed);
    expect(stages[1].state, StageStepState.completed);
    expect(stages[2].state, StageStepState.current);
    expect(stages[3].state, StageStepState.upcoming);

    // Stage 1: recorded milestone wins
    expect(stages[1].dateKind, StageDateKind.recorded);
    expect(stages[1].instantText, '2027-01-03T10:00:00Z');

    // Stage 2: broker-specified estimate wins over derived
    expect(stages[2].dateKind, StageDateKind.estimated);
    expect(stages[2].calendarDate, DateTime.utc(2027, 1, 15));

    // Stage 3: derived from fundedAt (2027-01-02) + round(60 * 3 / 6) = +30d
    expect(stages[3].dateKind, StageDateKind.estimated);
    expect(stages[3].calendarDate, DateTime.utc(2027, 2, 1));
  });

  test('resolveOpportunityStages marks stages pending with no dates', () {
    final detail = ListingDetail.fromJson(_baseListingJson(stage: 0));
    final stages = resolveOpportunityStages(detail, null);
    expect(stages.every((s) => s.dateKind == StageDateKind.pending), isTrue);
    expect(stages[0].state, StageStepState.current);
    expect(stages[1].state, StageStepState.upcoming);
  });
}
