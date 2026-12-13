import 'package:shehnat_investor/models/json_read.dart';

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
String _id(String value) {
  if (!_uuid.hasMatch(value)) throw const FormatException('Invalid equity UUID');
  return value;
}
void _flags(Map<String,dynamic> json) {
  if (reqBool(json,'capitalStatementAvailable') || reqBool(json,'financialExecutionEnabled')) {
    throw const FormatException('Unsupported equity capabilities');
  }
}
class EquityAccess {
  EquityAccess.fromJson(Map<String,dynamic> json)
    : eligible=reqBool(json,'eligible'),
      capitalStatementAvailable=reqBool(json,'capitalStatementAvailable'),
      financialExecutionEnabled=reqBool(json,'financialExecutionEnabled') {
    _flags(json);
    if (!eligible) throw const FormatException('Shareholder access denied');
  }
  final bool eligible,capitalStatementAvailable,financialExecutionEnabled;
}
class EquityDistribution {
  EquityDistribution.fromJson(Map<String,dynamic> json)
    : id=_id(reqString(json,'id')),amountCents=reqCents(json,'amount_cents'),
      postedAt=reqString(json,'posted_at'),journalId=_id(reqString(json,'ledger_transaction_id')) {
    if (!RegExp(r'^[1-9][0-9]*$').hasMatch(amountCents) ||
        BigInt.parse(amountCents)>BigInt.parse('9223372036854775807') ||
        DateTime.tryParse(postedAt)?.isUtc!=true) {
      throw const FormatException('Invalid posted distribution');
    }
  }
  final String id,amountCents,postedAt,journalId;
}
class EquityStatement {
  EquityStatement.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(reqItems(json,EquityDistribution.fromJson)),
      nextCursor=optString(json,'nextCursor') {
    _flags(json);
    if(reqString(json,'currency')!='USD'||!json.containsKey('nextCursor')||items.length>50||
       (nextCursor!=null&&(items.length!=50||items.last.id!=_id(nextCursor!)))) {
      throw const FormatException('Invalid equity statement');
    }
    for(var i=1;i<items.length;i++){
      if(items[i].id.compareTo(items[i-1].id)>=0)throw const FormatException('Invalid statement order');
    }
  }
  EquityStatement._(List<EquityDistribution> rows,this.nextCursor):items=List.unmodifiable(rows);
  final List<EquityDistribution> items;
  final String? nextCursor;
  /// Display-only sum of loaded, server-reconciled own posted distributions.
  /// UUID keyset pages are not a dated or account-wide balance snapshot.
  String get loadedDistributionCents => items.fold<BigInt>(
    BigInt.zero, (sum, row) => sum + BigInt.parse(row.amountCents)).toString();
  EquityStatement append(EquityStatement page){
    final cursor=nextCursor;
    if(cursor==null||page.items.any((row)=>row.id.compareTo(cursor)>=0)||
       (page.nextCursor!=null&&page.nextCursor!.compareTo(cursor)>=0)) {
      throw const FormatException('Invalid cursor');
    }
    return EquityStatement._([...items,...page.items],page.nextCursor);
  }
}
