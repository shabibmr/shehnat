/// A display-only ratio of the two authoritative amounts already shown on
/// screen. Round down to 0.01%; do not report invalid or oversubscribed data as
/// zero or full. Never use this presentation value for financial eligibility.
int? fundingBasisPoints(String raisedCents, String targetCents) {
  final raised = BigInt.tryParse(raisedCents);
  final target = BigInt.tryParse(targetCents);
  if (raised == null || target == null || target <= BigInt.zero ||
      raised < BigInt.zero || raised > target) {
    return null;
  }
  return (raised * BigInt.from(10000) ~/ target).toInt();
}
