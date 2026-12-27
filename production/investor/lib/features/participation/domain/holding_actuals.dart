import 'package:shehnat_investor/participation/data.dart';

/// A held trade's estimate beside what has been recorded so far.
final class HoldingActuals {
  HoldingActuals(ListingProgress progress)
    : target = BigInt.parse(progress.expectedCostCents),
      expectedSale = BigInt.parse(progress.expectedSaleCents),
      received = BigInt.parse(progress.receivedSaleCents),
      expenses = BigInt.parse(progress.paidExpenseCents),
      // Until every sale is collected, sales less expenses is not a result.
      isFinal =
          progress.shipments.isNotEmpty &&
          progress.shipments.every((s) => s.collection?.closed ?? false);

  final BigInt target, expectedSale, received, expenses;
  final bool isFinal;

  BigInt get estimatedGross => expectedSale - target;
  BigInt get estimatedFee => serviceFee(expectedSale, estimatedGross);
  BigInt get estimatedNet => estimatedGross - estimatedFee;

  BigInt? get actualGross => isFinal ? received - expenses : null;
  BigInt? get actualFee =>
      isFinal ? serviceFee(received, received - expenses) : null;
  BigInt? get actualNet => isFinal ? actualGross! - actualFee! : null;

  /// 1% of sales, rounded half up, never more than the gross profit.
  static BigInt serviceFee(BigInt sale, BigInt gross) {
    if (gross <= BigInt.zero) return BigInt.zero;
    final halfUp = (sale + BigInt.from(50)) ~/ BigInt.from(100);
    return halfUp < gross ? halfUp : gross;
  }
}
