import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';

final class InvestmentCalculatorDraft {
  const InvestmentCalculatorDraft(this.listingId, this.amountCents);
  final String listingId, amountCents;
}

/// Full-funding scenario based on approved terms. Never authorizes settlement.
final class ProjectionTerms {
  const ProjectionTerms({
    required this.target, required this.expectedSale,
    required this.brokerCapital, required this.treasuryCapital,
    required this.poolMillionths, required this.minimum,
    required this.maximum, required this.shareholderBps,
  });

  factory ProjectionTerms.fromApproved(
    ListingDetail detail, CurrentFundingAllocation funding,
  ) {
    final l = detail.listing;
    final share = l.shareholder;
    final target = BigInt.parse(l.fundingTargetCents);
    final sale = BigInt.parse(l.expectedSaleCents);
    final remaining = BigInt.parse(detail.remainingCents);
    final raised = BigInt.parse(detail.raisedCents);
    final minimum = BigInt.parse(l.minimumInvestmentCents);
    final broker = BigInt.parse(funding.progress.managerDepositCents);
    final treasury = BigInt.parse(funding.treasuryStandInCents ?? '0');
    final pool = percentMillionths(l.investorProfitPct);
    final demo = detail.ruleCode == 'demo_ordinary' && detail.ruleRevision == 1;
    final ordinary = detail.ruleCode == 'listing_settlement' && detail.ruleRevision > 0;
    if ((!demo && !ordinary) ||
        detail.approvedVersionId.trim().isEmpty ||
        detail.status != 'live' || funding.progress.status != 'live' ||
        funding.progress.id.toLowerCase() != l.id.toLowerCase() ||
        funding.progress.targetCents != l.fundingTargetCents ||
        funding.progress.remainingCents != detail.remainingCents ||
        funding.progress.raisedCents != detail.raisedCents ||
        share.depositWaived != funding.depositWaived ||
        (share.depositWaived && share.standInCents != funding.treasuryStandInCents) ||
        target <= BigInt.zero || sale < BigInt.zero ||
        minimum <= BigInt.zero || minimum > target ||
        broker < BigInt.zero || treasury < BigInt.zero ||
        broker + treasury >= target || remaining <= BigInt.zero ||
        raised != target - remaining || raised < broker + treasury ||
        pool < BigInt.from(demo ? 250000 : 400000) ||
        pool > BigInt.from(950000)) {
      throw const FormatException('Unmatched or unsupported projection terms');
    }
    final bps = share.shareholderShareBps;
    if (share.isShareholderListing &&
        (bps == null || bps < 7500 || bps > 10000 ||
          share.reserveShareBps != 10000 - bps)) {
      throw const FormatException('Unsupported shareholder disclosure');
    }
    final cap = BigInt.from(9999999999);
    final max = remaining < cap ? remaining : cap;
    final min = minimum < remaining ? minimum : remaining;
    if (min > max) throw const FormatException('Unavailable amount range');
    return ProjectionTerms(
      target: target, expectedSale: sale, brokerCapital: broker,
      treasuryCapital: treasury, poolMillionths: pool, minimum: min,
      maximum: max, shareholderBps: share.isShareholderListing ? bps : null,
    );
  }

  final BigInt target, expectedSale, brokerCapital, treasuryCapital;
  final BigInt poolMillionths, minimum, maximum;
  final int? shareholderBps;
}

BigInt percentMillionths(String value) {
  if (!RegExp(r'^(0|[1-9][0-9]{0,2})(\.[0-9]{1,4})?$').hasMatch(value)) {
    throw const FormatException('Invalid percentage');
  }
  final p = value.split('.');
  final scaled = BigInt.parse(p.first) * BigInt.from(10000) +
      BigInt.parse(p.length == 2 ? p.last.padRight(4, '0') : '0');
  if (scaled > BigInt.from(1000000)) throw const FormatException('Invalid percentage');
  return scaled;
}

String formatMillionthsPercent(BigInt value) {
  final scale = BigInt.from(10000);
  final fraction = (value % scale).toString().padLeft(4, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '${value ~/ scale}${fraction.isEmpty ? '' : '.$fraction'}%';
}

/// Signed largest-remainder allocation, as in calculator-v1.1.mjs.
/// Group IDs are hypothetical; actual settlement uses contribution IDs.
Map<String, BigInt> allocateProjectionPool(BigInt pool, Map<String, BigInt> capital) {
  final total = capital.values.fold(BigInt.zero, (a, b) => a + b);
  if (total <= BigInt.zero || capital.values.any((v) => v < BigInt.zero)) {
    throw const FormatException('Invalid projected capital');
  }
  final size = pool.abs();
  final shares = {for (final e in capital.entries) e.key: size * e.value ~/ total};
  final order = capital.keys.where((k) => capital[k]! > BigInt.zero).toList()
    ..sort((a, b) {
      final rem = (size * capital[b]! % total).compareTo(size * capital[a]! % total);
      return rem != 0 ? rem : a.compareTo(b);
    });
  var left = size - shares.values.fold(BigInt.zero, (a, b) => a + b);
  for (final key in order) {
    if (left == BigInt.zero) break;
    shares[key] = shares[key]! + BigInt.one;
    left -= BigInt.one;
  }
  if (left != BigInt.zero) throw StateError('Projection rounding failed');
  return {for (final e in shares.entries) e.key: pool.isNegative ? -e.value : e.value};
}

final class InvestmentProjection {
  const InvestmentProjection({
    required this.terms, required this.investment, required this.otherCapital,
    required this.sale, required this.gross, required this.fee,
    required this.net, required this.management, required this.brokerCapitalResult,
    required this.otherResult, required this.yourResult,
    required this.treasuryResult, required this.shareholder, required this.reserve,
  });
  final ProjectionTerms terms;
  final BigInt investment, otherCapital, sale, gross, fee, net, management;
  final BigInt brokerCapitalResult, otherResult, yourResult, treasuryResult;
  final BigInt shareholder, reserve;
  BigInt get brokerMargin => management + brokerCapitalResult;
  BigInt get treasuryRetained => treasuryResult - shareholder - reserve;
  BigInt get payout => investment + yourResult;
  String get roi {
    final bps = (yourResult.abs() * BigInt.from(20000) + investment) ~/
        (investment * BigInt.from(2));
    final sign = yourResult.isNegative && bps != BigInt.zero ? '-' : '';
    return '$sign${bps ~/ BigInt.from(100)}.${(bps % BigInt.from(100)).toString().padLeft(2, '0')}%';
  }
}

final class ExceptionalProjectedLoss implements Exception {
  const ExceptionalProjectedLoss();
}

/// Half-up 1% fee capped at the gross profit, then the management share. What
/// is left of [net] belongs to everyone who contributed capital.
({BigInt gross, BigInt fee, BigInt net, BigInt management}) _tradeResult(
  BigInt target, BigInt sale, BigInt poolMillionths,
) {
  final gross = sale - target;
  final halfUp = (sale + BigInt.from(50)) ~/ BigInt.from(100);
  final fee = gross > BigInt.zero ? (halfUp < gross ? halfUp : gross) : BigInt.zero;
  final net = gross - fee;
  final million = BigInt.from(1000000);
  final management = net > BigInt.zero
      ? net * (million - poolMillionths) ~/ million : BigInt.zero;
  return (gross: gross, fee: fee, net: net, management: management);
}

/// Expected profit (or loss) shared by all contributors at full funding.
BigInt expectedInvestorsProfit(ListingSummary listing) {
  final result = _tradeResult(
    BigInt.parse(listing.fundingTargetCents),
    BigInt.parse(listing.expectedSaleCents),
    percentMillionths(listing.investorProfitPct),
  );
  return result.net - result.management;
}

/// Reference V1.1: half-up capped fee, management share, signed capital pool.
/// Cost is the approved funding target; the stress case changes only sales.
InvestmentProjection projectInvestment(
  ProjectionTerms terms, BigInt amount, {bool lossScenario = false}
) {
  if (amount < terms.minimum || amount > terms.maximum || amount <= BigInt.zero) {
    throw const FormatException('Invalid preferred investment');
  }
  final other = terms.target - terms.brokerCapital - terms.treasuryCapital - amount;
  if (other < BigInt.zero) throw const FormatException('Capital exceeds target');
  final sale = lossScenario ? terms.target * BigInt.from(80) ~/ BigInt.from(100)
      : terms.expectedSale;
  if (sale < BigInt.zero) throw const ExceptionalProjectedLoss();
  final (:gross, :fee, :net, :management) =
      _tradeResult(terms.target, sale, terms.poolMillionths);
  final allocations = allocateProjectionPool(net - management, {
    'broker': terms.brokerCapital, 'other': other,
    'treasury': terms.treasuryCapital, 'you': amount,
  });
  final treasury = allocations['treasury']!;
  final shareholder = treasury > BigInt.zero && terms.shareholderBps != null
      ? treasury * BigInt.from(terms.shareholderBps!) ~/ BigInt.from(10000)
      : BigInt.zero;
  final reserve = treasury > BigInt.zero && terms.shareholderBps != null
      ? treasury - shareholder : BigInt.zero;
  final result = InvestmentProjection(
    terms: terms, investment: amount, otherCapital: other, sale: sale,
    gross: gross, fee: fee, net: net, management: management,
    brokerCapitalResult: allocations['broker']!, otherResult: allocations['other']!,
    yourResult: allocations['you']!, treasuryResult: treasury,
    shareholder: shareholder, reserve: reserve,
  );
  if (result.payout < BigInt.zero ||
      result.brokerMargin + result.otherResult + result.yourResult +
          result.treasuryRetained + result.shareholder + result.reserve != net) {
    throw StateError('Projection does not conserve profit or loss');
  }
  return result;
}

InvestmentCalculatorDraft? draftForAmount(
  ListingDetail detail, ProjectionTerms terms, String raw,
) {
  try {
    final cents = centsFromUsd(raw);
    if (validateContribution(cents, terms.maximum.toString(),
        terms.maximum.toString(), terms.minimum.toString()) != null) {
      return null;
    }
    return InvestmentCalculatorDraft(detail.listing.id, cents);
  } on FormatException {
    return null;
  }
}
