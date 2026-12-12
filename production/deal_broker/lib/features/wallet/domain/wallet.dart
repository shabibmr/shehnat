typedef WalletJson=Map<String,dynamic>;
String walletId(Object? v){
  if(v is! String||!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v))throw const FormatException('Invalid identifier');
  return v;
}
BigInt walletCents(Object? v,{bool signed=false}){
  if(v is! String||!(signed?RegExp(r'^-?(0|[1-9][0-9]{0,19})$'):RegExp(r'^(0|[1-9][0-9]{0,19})$')).hasMatch(v))throw const FormatException('Invalid cents');
  return BigInt.parse(v);
}
String walletMoney(BigInt v){
  final n=v.abs(),h=BigInt.from(100);
  return '${v.isNegative?'-':''}${n~/h}.${(n%h).toString().padLeft(2,'0')}';
}
DateTime walletDate(Object? v){
  if(v is! String||!RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(v))throw const FormatException('Invalid timestamp');
  return DateTime.parse(v).toUtc();
}
final class WalletBalance {
  WalletBalance.fromJson(WalletJson j):balance=walletCents(j['walletBalanceCents'],signed:true),
    withdrawalHold=walletCents(j['withdrawalHoldCents']),complianceHold=walletCents(j['complianceHoldCents']),
    restricted=j['withdrawalRestricted'] as bool,enabled=j['withdrawalRequestsEnabled']==true,withdrawalGateKnown=j['withdrawalRequestsEnabled'] is bool,internalFundingEnabled=j['financialExecutionEnabled'] as bool {
    if(j['currency']!='USD')throw const FormatException('Unexpected currency');
  }
  final BigInt balance,withdrawalHold,complianceHold;
  final bool restricted,enabled,withdrawalGateKnown,internalFundingEnabled;
  // Holds are separate ledger accounts, not deducted from wallet again.
  bool canRequest(BigInt amount)=>enabled&&!restricted&&amount>BigInt.zero&&
    amount<=BigInt.from(1000000000)&&amount<=balance;
}
final class WalletTransaction {
  WalletTransaction.fromJson(WalletJson j):id=walletId(j['id']),kind=j['kind'] as String,
    amount=walletCents(j['amount_cents'],signed:true),postedAt=walletDate(j['posted_at']){
    if(j['account_kind']!='wallet'||amount==BigInt.zero)throw const FormatException('Invalid wallet entry');
  }
  final String id,kind;
  final BigInt amount;
  final DateTime postedAt;
}
final class TransactionPage {
  TransactionPage.fromJson(WalletJson j):items=List.unmodifiable((j['items'] as List).map((e)=>
    WalletTransaction.fromJson(Map<String,dynamic>.from(e as Map)))),
    nextCursor=j['nextCursor']==null?null:walletId(j['nextCursor']){
    if(items.map((e)=>e.id).toSet().length!=items.length||
      (nextCursor!=null&&(items.isEmpty||items.last.id!=nextCursor)))throw const FormatException('Invalid page');
  }
  final List<WalletTransaction> items;
  final String? nextCursor;
}
final class WithdrawalRecord {
  WithdrawalRecord.fromJson(WalletJson j):id=walletId(j['id']),partyId=walletId(j['party_id']),
    amount=walletCents(j['amount_cents']),status=j['status'] as String,version=j['version'] as int,
    bankName=j['bank_name_snapshot'] as String?,lastFour=j['bank_last_four_snapshot'] as String?,
    holdStatus=j['hold_status'] as String,createdAt=walletDate(j['created_at']),
    financeApproved=j['finance_approved_by']!=null,ownerApproved=j['owner_approved_by']!=null {
    if(amount<=BigInt.zero||version<1||(lastFour!=null&&!RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(lastFour!)))throw const FormatException('Invalid withdrawal');
  }
  final String id,partyId,status,holdStatus;
  bool get ownerApprovalRequired=>amount>=BigInt.from(1000000);
  final String? bankName,lastFour;
  final BigInt amount;
  final int version;
  final DateTime createdAt;
  final bool financeApproved,ownerApproved;
}
final class WithdrawalPage {
  WithdrawalPage.fromJson(WalletJson j):items=List.unmodifiable((j['items'] as List).map((e)=>
    WithdrawalRecord.fromJson(Map<String,dynamic>.from(e as Map)))),
    hasMore=j['hasMore'] as bool,externalPayoutEnabled=j['externalPayoutEnabled'] as bool;
  final List<WithdrawalRecord> items;
  final bool hasMore,externalPayoutEnabled;
}
/// Only a trusted, server-backed verified destination selector may construct
/// this model. The request endpoint independently checks ownership and status.
final class VerifiedDestination {
  VerifiedDestination({required this.id,required this.partyId,required this.maskedLabel,
    required bool verified,required bool active}){
    walletId(id);walletId(partyId);
    if(!verified||!active||maskedLabel.trim().isEmpty)throw StateError('Verified destination required');
  }
  final String id,partyId,maskedLabel;
}
final class WithdrawalIntent {
  WithdrawalIntent({required this.actorId,required this.partyId,required this.bankId,
    required this.amountCents,required this.key,this.maskedLabel}){
    walletId(actorId);walletId(partyId);walletId(bankId);
    final n=walletCents(amountCents);
    if(n<BigInt.one||n>BigInt.from(1000000000)||!RegExp(r'^[A-Za-z0-9_.:-]{1,100}$').hasMatch(key))throw const FormatException('Invalid withdrawal intent');
  }
  final String actorId,partyId,bankId,amountCents,key;
  final String? maskedLabel;
}
final class WithdrawalReceipt {
  WithdrawalReceipt.fromJson(WalletJson j):id=walletId(j['id']),status=j['status'] as String,
    version=j['version'] as int,replayed=j['replayed'] as bool{
    if(version<1||!const {'pending','review','approved','rejected','paid','failed'}.contains(status))throw const FormatException('Invalid withdrawal receipt');
  }
  final String id,status;
  final int version;
  final bool replayed;
}

bool sameWithdrawalIntent(WithdrawalIntent a,WithdrawalIntent b)=>a.actorId==b.actorId&&a.partyId==b.partyId&&a.bankId==b.bankId&&a.amountCents==b.amountCents&&a.key==b.key;
WalletJson encodeWithdrawalIntent(WithdrawalIntent i)=>{'actorId':i.actorId,'partyId':i.partyId,'bankId':i.bankId,'amountCents':i.amountCents,'key':i.key,'maskedLabel':i.maskedLabel};
WithdrawalIntent decodeWithdrawalIntent(WalletJson j)=>WithdrawalIntent(actorId:j['actorId'] as String,partyId:j['partyId'] as String,bankId:j['bankId'] as String,amountCents:j['amountCents'] as String,key:j['key'] as String,maskedLabel:j['maskedLabel'] as String?);
final class SavedWithdrawal{
 const SavedWithdrawal(this.intent,this.receipt);
 final WithdrawalIntent intent;final WithdrawalReceipt receipt;
}
bool cursorBefore(String id,String before)=>walletId(id).toLowerCase().compareTo(walletId(before).toLowerCase())<0;
List<WalletTransaction> filterWalletDates(List<WalletTransaction> items,{DateTime? from,DateTime? until}){
 if(from!=null&&until!=null&&!from.isBefore(until))throw ArgumentError('Invalid date range');
 return items.where((t)=>(from==null||!t.postedAt.isBefore(from))&&(until==null||t.postedAt.isBefore(until))).toList();
}
