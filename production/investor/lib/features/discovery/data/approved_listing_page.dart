import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/models/records.dart';

/// Both dashboard and discovery use the same approved listing projection.
(List<ListingSummary>, bool) readApprovedListingPage(Map<String, dynamic> json) {
  final rows = ListingSummary.listFromJson(json);
  final more = reqBool(json, 'hasMore');
  final ids = <String>{};
  for (final row in rows) {
    final target = BigInt.parse(row.fundingTargetCents);
    final minimum = BigInt.parse(row.minimumInvestmentCents);
    if (row.id.trim().isEmpty || !ids.add(row.id.toLowerCase()) ||
        row.name.trim().isEmpty || target <= BigInt.zero ||
        minimum <= BigInt.zero || minimum > target ||
        BigInt.parse(row.expectedSaleCents) < BigInt.zero ||
        row.cycleDays < 1) {
      throw const FormatException('Invalid approved listing page');
    }
  }
  if (rows.length > 100 || (more && rows.isEmpty)) {
    throw const FormatException('Invalid approved listing page size');
  }
  return (rows, more);
}
