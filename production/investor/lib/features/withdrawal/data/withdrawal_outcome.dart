import 'package:shehnat_investor/models/json_read.dart';

import 'withdrawal_data.dart';

/// A recorded command outcome is not proof of an external bank transfer.
/// A missing outcome is not permission to abandon the saved request.
WithdrawalReceipt? readWithdrawalOutcome(Map<String, dynamic> json) {
  if (reqBool(json, 'executionAuthorized') || !json.containsKey('receipt')) {
    throw const FormatException('Invalid withdrawal outcome');
  }
  final state = reqString(json, 'state');
  if (state == 'unresolved' && json['receipt'] == null) {
    return null;
  }
  if (state != 'recorded' || json['receipt'] == null) {
    throw const FormatException('Invalid withdrawal outcome');
  }
  final receipt = asMap(json['receipt']);
  if (!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
      .hasMatch(reqString(receipt, 'id'))) {
    throw const FormatException('Invalid withdrawal outcome identifier');
  }
  return WithdrawalReceipt.fromJson({...receipt, 'replayed': true});
}
