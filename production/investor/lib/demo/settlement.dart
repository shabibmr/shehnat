/// Dart port of the ordinary-settlement path of
/// `production/financial-rules/calculator-v1.1.mjs`. BigInt cents, because a
/// Dart `int` on web is limited to 53 bits. Shareholder splits, expense
/// liabilities and late recoveries are not ported: the demo has none.
class Capital {
  const Capital(this.id, this.cents);
  final String id;
  final BigInt cents;
}

class Allocation {
  const Allocation(this.id, this.capital, this.result);
  final String id;
  final BigInt capital, result;
  BigInt get payout => capital + result;
}

class Settlement {
  const Settlement(this.fee, this.manager, this.pool, this.allocations);
  final BigInt fee, manager, pool;
  final List<Allocation> allocations;
}

/// Largest remainder, ties by id, so the parts always sum to [pool].
List<Allocation> allocate(BigInt pool, List<Capital> rows) {
  final total = rows.fold(BigInt.zero, (sum, row) => sum + row.cents);
  if (total <= BigInt.zero) throw StateError('no capital');
  final size = pool.abs();
  final shares = {for (final r in rows) r.id: size * r.cents ~/ total};
  var left = size - shares.values.fold(BigInt.zero, (a, b) => a + b);
  final byRemainder = [...rows]
    ..sort((a, b) {
      final order = (size * b.cents % total).compareTo(size * a.cents % total);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
  for (var i = 0; left > BigInt.zero; i++, left -= BigInt.one) {
    shares[byRemainder[i].id] = shares[byRemainder[i].id]! + BigInt.one;
  }
  return [
    for (final r in [...rows]..sort((a, b) => a.id.compareTo(b.id)))
      Allocation(
        r.id,
        r.cents,
        pool.isNegative ? -shares[r.id]! : shares[r.id]!,
      ),
  ];
}

Settlement settle({
  required List<Capital> contributions,
  required BigInt receipts,
  required BigInt paidCost,
  required BigInt poolPctMillionths,
}) {
  final million = BigInt.from(1000000);
  // The demo offers shares below the platform's 40% floor.
  if (poolPctMillionths < BigInt.from(250000) ||
      poolPctMillionths > BigInt.from(950000)) {
    throw StateError('pool percentage outside range');
  }
  final capital = contributions.fold(
    BigInt.zero,
    (sum, row) => sum + row.cents,
  );
  final gross = receipts - paidCost;
  final escrow = capital + receipts - paidCost;
  if (escrow < BigInt.zero) throw StateError('exceptional loss');
  var fee = BigInt.zero;
  if (gross > BigInt.zero) {
    final onePercent = (receipts + BigInt.from(50)) ~/ BigInt.from(100);
    fee = onePercent < gross ? onePercent : gross;
  }
  final net = gross - fee;
  final manager = net > BigInt.zero
      ? net * (million - poolPctMillionths) ~/ million
      : BigInt.zero;
  final pool = net - manager;
  final allocations = allocate(pool, contributions);
  final paid = allocations.fold(BigInt.zero, (sum, a) => sum + a.payout);
  if (allocations.any((a) => a.payout.isNegative) ||
      paid + manager + fee != escrow) {
    throw StateError('settlement conservation failure');
  }
  return Settlement(fee, manager, pool, allocations);
}
