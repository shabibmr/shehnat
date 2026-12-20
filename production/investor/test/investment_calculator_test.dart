import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/participation/data.dart';

ProjectionTerms terms({int sale = 12000000, int treasury = 0, int? bps}) =>
    ProjectionTerms(
      target: BigInt.from(10000000), expectedSale: BigInt.from(sale),
      brokerCapital: BigInt.from(treasury == 0 ? 2000000 : 0),
      treasuryCapital: BigInt.from(treasury),
      poolMillionths: BigInt.from(600000),
      minimum: BigInt.from(10000), maximum: BigInt.from(4000000),
      shareholderBps: bps,
    );

Map<String, dynamic> detailJson({bool waived = false, String code = 'listing_settlement'}) => {
  'id': 'listing', 'name': 'Rice', 'category_id': 'rice',
  'origin_country_id': 'IN', 'destination_country_id': 'AE',
  'funding_target_cents': '10000000', 'expected_sale_cents': '12000000',
  'minimum_investment_cents': '10000', 'manager_capital_pct': '20.0000',
  'investor_profit_pct': '60.0000', 'cycle_days': 90, 'stage': 0,
  'status': 'live', 'approved_version_id': 'version',
  'origin_name': 'India', 'destination_name': 'UAE',
  'raised_cents': '6000000', 'remaining_cents': '4000000',
  'financial_rule_code': code, 'financial_rule_revision': 1,
  if (waived) ...{
    'shareholder_listing': true, 'deposit_waived': true,
    'stand_in_cents': '2000000', 'stand_in_bps': 2000,
    'shareholder_share_bps': 7500, 'reserve_share_bps': 2500,
  },
};

Map<String, dynamic> fundingJson({bool waived = false}) => {
  'id': 'listing', 'status': 'live', 'target_cents': '10000000',
  'raised_cents': '6000000', 'remaining_cents': '4000000',
  'manager_deposit_cents': waived ? '0' : '2000000',
  'deposit_waived': waived,
  if (waived) 'stand_in_cents': '2000000',
};

void main() {
  test('ordinary example reconciles all margins and payout', () {
    final p = projectInvestment(terms(), BigInt.from(1000000));
    expect(p.otherCapital, BigInt.from(7000000));
    expect(p.fee, BigInt.from(120000));
    expect(p.management, BigInt.from(752000));
    expect(p.brokerCapitalResult, BigInt.from(225600));
    expect(p.brokerMargin, BigInt.from(977600));
    expect(p.otherResult, BigInt.from(789600));
    expect(p.yourResult, BigInt.from(112800));
    expect(p.payout, BigInt.from(1112800));
    expect(p.roi, '11.28%');
    final larger = projectInvestment(terms(), BigInt.from(2500000));
    expect(larger.yourResult, BigInt.from(282000));
    expect(larger.payout, BigInt.from(2782000));
    expect(larger.roi, '11.28%');
  });

  test('loss and zero gross: no fee or management profit', () {
    final p = projectInvestment(terms(), BigInt.from(1000000), lossScenario: true);
    expect(p.fee, BigInt.zero);
    expect(p.management, BigInt.zero);
    expect(p.yourResult, BigInt.from(-200000));
    expect(p.payout, BigInt.from(800000));
    expect(p.roi, '-20.00%');
    final zero = projectInvestment(terms(sale: 10000000), BigInt.from(1000000));
    expect(zero.yourResult, BigInt.zero);
    expect(zero.roi, '0.00%');
  });

  test('fee cap and signed largest remainder preserve cents', () {
    final p = projectInvestment(terms(sale: 10000001), BigInt.from(1000000));
    expect(p.fee, BigInt.one);
    expect(p.net, BigInt.zero);
    final rounded = projectInvestment(terms(sale: 12000050), BigInt.from(1000000));
    expect(rounded.fee, BigInt.from(120001));
    expect(allocateProjectionPool(BigInt.from(-2), {
      'a': BigInt.one, 'b': BigInt.one, 'c': BigInt.one, 'z': BigInt.zero,
    }), {'a': -BigInt.one, 'b': -BigInt.one, 'c': BigInt.zero, 'z': BigInt.zero});
    expect(percentMillionths('60.1234'), BigInt.from(601234));
    expect(() => percentMillionths('60.12345'), throwsFormatException);
  });

  test('stand-in profit split does not change ordinary investor margin', () {
    final p = projectInvestment(terms(treasury: 2000000, bps: 7500), BigInt.from(1000000));
    expect(p.brokerCapitalResult, BigInt.zero);
    expect(p.treasuryResult, BigInt.from(225600));
    expect(p.shareholder, BigInt.from(169200));
    expect(p.reserve, BigInt.from(56400));
    expect(p.treasuryRetained, BigInt.zero);
    expect(p.yourResult, BigInt.from(112800));
    final loss = projectInvestment(p.terms, p.investment, lossScenario: true);
    expect(loss.treasuryResult, BigInt.from(-400000));
    expect(loss.shareholder, BigInt.zero);
    expect(loss.reserve, BigInt.zero);
  });

  test('approved source, demo, mismatched snapshot and unknown rules', () {
    final detail = ListingDetail.fromJson(detailJson());
    final funding = CurrentFundingAllocation.fromJson(fundingJson());
    expect(ProjectionTerms.fromApproved(detail, funding).maximum, BigInt.from(4000000));
    expect(() => ProjectionTerms.fromApproved(detail,
      CurrentFundingAllocation.fromJson({...fundingJson(), 'id': 'different'})), throwsFormatException);
    expect(() => ProjectionTerms.fromApproved(
      ListingDetail.fromJson(detailJson(code: 'unknown')), funding), throwsFormatException);
    expect(() => ProjectionTerms.fromApproved(detail,
      CurrentFundingAllocation.fromJson(fundingJson(waived: true))), throwsFormatException);
    expect(ProjectionTerms.fromApproved(ListingDetail.fromJson(detailJson(waived: true)),
      CurrentFundingAllocation.fromJson(fundingJson(waived: true))).shareholderBps, 7500);
    final demo = ListingDetail.fromJson({...detailJson(code: 'demo_ordinary'),
      'investor_profit_pct': '25'});
    expect(ProjectionTerms.fromApproved(demo, funding).poolMillionths, BigInt.from(250000));
  });

  test('cubit validates handoff without consent', () {
    final cubit = InvestmentCalculatorCubit();
    addTearDown(cubit.close);
    final d = ListingDetail.fromJson(detailJson());
    final f = CurrentFundingAllocation.fromJson(fundingJson());
    final t = ProjectionTerms.fromApproved(d, f);
    cubit.changeAmount('10000.01');
    expect(cubit.draftFor(d, f)?.amountCents, '1000001');
    expect(cubit.evaluate(t)?.investment, BigInt.from(1000001));
    cubit.changeScenario(true);
    expect(cubit.evaluate(t)!.yourResult.isNegative, isTrue);
    for (final invalid in ['', '0', '99.99', '40000.01', '1e3', '100.001']) {
      cubit.changeAmount(invalid);
      expect(cubit.evaluate(t), isNull);
      expect(cubit.draftFor(d, f), isNull);
    }
  });
}
