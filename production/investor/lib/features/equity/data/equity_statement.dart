import 'package:shehnat_investor/models/json_read.dart';

class EquityAccess {
  EquityAccess.fromJson(Map<String,dynamic> json)
    : eligible=reqBool(json,'eligible'),
      capitalStatementAvailable=reqBool(json,'capitalStatementAvailable'),
      financialExecutionEnabled=reqBool(json,'financialExecutionEnabled');
  final bool eligible,capitalStatementAvailable,financialExecutionEnabled;
}

class EquityDistribution {
  EquityDistribution.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'),amountCents=reqCents(json,'amount_cents'),
      postedAt=reqString(json,'posted_at'),journalId=reqString(json,'ledger_transaction_id') {
    if(id.isEmpty||journalId.isEmpty||BigInt.parse(amountCents)<=BigInt.zero)throw const FormatException('Invalid posted distribution');
  }
  final String id,amountCents,postedAt,journalId;
}

class EquityStatement {
  EquityStatement.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(reqItems(json,EquityDistribution.fromJson)),
      nextCursor=optString(json,'nextCursor') {
    if(reqString(json,'currency')!='USD'||(nextCursor!=null&&(items.isEmpty||items.last.id!=nextCursor))){
      throw const FormatException('Invalid equity statement');
    }
  }
  EquityStatement._(List<EquityDistribution> rows,this.nextCursor):items=List.unmodifiable(rows);
  final List<EquityDistribution> items;
  final String? nextCursor;
  EquityStatement append(EquityStatement page){
    if(nextCursor==null||(page.nextCursor!=null&&page.nextCursor!.compareTo(nextCursor!)>=0))throw const FormatException('Invalid cursor');
    return EquityStatement._({for(final row in items)row.id:row,for(final row in page.items)row.id:row}.values.toList(),page.nextCursor);
  }
}
