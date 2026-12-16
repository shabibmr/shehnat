import 'package:shehnat_investor/models/json_read.dart';
import 'bank_account_data.dart';

final _uuid=RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
final _suffix=RegExp(r'^[A-Z0-9]{1,4}$');

class ArchivedBankEvent {
  ArchivedBankEvent.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), accountId=reqString(json,'accountId'),
      currentBankName=reqString(json,'currentBankName'),
      currentLastFour=optString(json,'currentLastFour'),
      currentlyActive=reqBool(json,'currentlyActive'),
      event=BankVerificationEvent.fromJson(json) {
    if (!_uuid.hasMatch(id)||!_uuid.hasMatch(accountId)||currentBankName.trim().isEmpty||
        (currentLastFour!=null&&!_suffix.hasMatch(currentLastFour!))) {
      throw const FormatException('Invalid archived bank event');
    }
  }
  final String id,accountId,currentBankName;
  final String? currentLastFour;
  final bool currentlyActive;
  final BankVerificationEvent event;
}

class BankHistoryPage {
  BankHistoryPage.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(reqItems(json,ArchivedBankEvent.fromJson)),
      nextCursor=optString(json,'nextCursor') {
    if(items.length>50||items.map((e)=>e.id).toSet().length!=items.length||
        (nextCursor!=null&&(items.length!=50||nextCursor!=items.last.id))) {
      throw const FormatException('Invalid bank history page');
    }
  }
  const BankHistoryPage._(this.items,this.nextCursor);
  final List<ArchivedBankEvent> items;
  final String? nextCursor;
  BankHistoryPage append(BankHistoryPage page) {
    final seen=items.map((e)=>e.id).toSet();
    if(nextCursor==null||page.nextCursor==nextCursor||page.items.any((e)=>seen.contains(e.id))) {
      throw const FormatException('Bank history page did not advance');
    }
    return BankHistoryPage._(List.unmodifiable([...items,...page.items]),page.nextCursor);
  }
}
