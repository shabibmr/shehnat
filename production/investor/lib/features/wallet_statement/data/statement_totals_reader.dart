import 'package:shehnat_investor/models/json_read.dart';

import '../domain/statement_period.dart';
import '../domain/statement_totals.dart';

StatementTotals readStatementTotals(Map<String, dynamic> json) {
  final period = StatementPeriod.parse(
    reqString(json, 'from'),
    reqString(json, 'through'),
  );
  if (period == null || reqString(json, 'currency') != 'USD') {
    throw const FormatException('Invalid wallet period or currency');
  }
  return StatementTotals(
    period: period,
    asOf: DateTime.parse(reqString(json, 'asOf')),
    snapshot: reqString(json, 'snapshot'),
    count: reqString(json, 'journalCount'),
    opening: reqCents(json, 'openingCents'),
    credits: reqCents(json, 'creditsCents'),
    debits: reqCents(json, 'debitsCents'),
    closing: reqCents(json, 'closingCents'),
    withdrawal: reqCents(json, 'withdrawalHoldCents'),
    compliance: reqCents(json, 'complianceHoldCents'),
  );
}
