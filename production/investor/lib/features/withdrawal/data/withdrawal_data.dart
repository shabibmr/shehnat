import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/submission.dart';

class VerifiedBank {
  VerifiedBank.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), name=reqString(json,'bank_name'),
      lastFour=optString(json,'account_last_four'), version=reqInt(json,'version'),
      isDefault=json.containsKey('is_default')?reqBool(json,'is_default'):null;
  final String id,name;
  final String? lastFour;
  final int version;
  final bool? isDefault;
  String get label => '$name${lastFour == null ? '' : ' · •••• $lastFour'}';
}

class WithdrawalOptions {
  WithdrawalOptions.fromJson(Map<String,dynamic> json)
    : enabled=reqBool(json,'requestEnabled'),
      maxAmountCents=reqCents(json,'maxAmountCents'),
      hasMoreBanks=reqBool(json,'hasMoreBanks'),
      banks=List.unmodifiable(reqItems({'items':json['banks']},VerifiedBank.fromJson)),
      nextBankCursor=optString(json,'nextBankCursor') {
    if(hasMoreBanks!=(nextBankCursor!=null)||
        (nextBankCursor!=null&&(banks.isEmpty||banks.last.id!=nextBankCursor))||
        banks.map((b)=>b.id).toSet().length!=banks.length){
      throw const FormatException('Invalid bank page');
    }
  }
  const WithdrawalOptions._(this.enabled,this.maxAmountCents,this.hasMoreBanks,this.banks,this.nextBankCursor);
  final bool enabled,hasMoreBanks;
  final String maxAmountCents;
  final List<VerifiedBank> banks;
  final String? nextBankCursor;
  VerifiedBank? get preferredBank {
    final defaults=banks.where((b)=>b.isDefault==true);
    return defaults.length==1?defaults.single:null;
  }
  WithdrawalOptions append(WithdrawalOptions page){
    final after=nextBankCursor;
    if(after==null||page.banks.any((b)=>b.id.compareTo(after)<=0)){
      throw const FormatException('Bank page did not advance');
    }
    return WithdrawalOptions._(page.enabled,page.maxAmountCents,page.hasMoreBanks,
      List.unmodifiable([...banks,...page.banks]),page.nextBankCursor);
  }
}

class WithdrawalRecord {
  WithdrawalRecord.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), amountCents=reqCents(json,'amount_cents'),
      status=reqString(json,'status'), holdStatus=reqString(json,'hold_status'),
      bankName=optString(json,'bank_name_snapshot'),
      lastFour=optString(json,'bank_last_four_snapshot'), createdAt=reqString(json,'created_at'),
      payoutJournalId=optString(json,'payout_journal_id'),
      payoutSentOn=optString(json,'payout_sent_on'),
      payoutConfirmedAt=optString(json,'payout_confirmed_at') {
    if (payoutJournalId != null || payoutSentOn != null || payoutConfirmedAt != null) {
      if (status != 'paid' || holdStatus != 'consumed' ||
          payoutJournalId == null || !_journalId.hasMatch(payoutJournalId!) ||
          payoutSentOn == null || !_day.hasMatch(payoutSentOn!) ||
          DateTime.tryParse(payoutSentOn!) == null ||
          payoutConfirmedAt == null || DateTime.tryParse(payoutConfirmedAt!) == null) {
        throw const FormatException('Invalid payout confirmation');
      }
    }
  }
  static final _journalId=RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  static final _day=RegExp(r'^\d{4}-\d{2}-\d{2}$');
  final String id,amountCents,status,holdStatus,createdAt;
  final String? bankName,lastFour,payoutJournalId,payoutSentOn,payoutConfirmedAt;
  String get statusExplanation => switch ((status,holdStatus)) {
    ('pending','held') || ('review','held') => 'Awaiting approval. Funds are held.',
    ('approved','held') => 'Approved for payout. Funds remain held; payment is not confirmed.',
    ('processing','held') => 'Payout processing is recorded. Funds remain held; payment is not confirmed.',
    ('paid','consumed') => payoutJournalId == null ? 'Payout recorded as paid; no payout journal is linked here.' : 'Payout confirmed by the server. The withdrawal hold was consumed.',
    ('failed','released') => 'Payout failure confirmed. The withdrawal hold was released; check the wallet ledger.',
    ('rejected','released') => 'Request rejected. The withdrawal hold was released; check the wallet ledger.',
    ('cancelled','released') => 'Request cancelled. The withdrawal hold was released; check the wallet ledger.',
    _ => 'The recorded status and hold cannot establish the payout outcome. Refresh or contact support.',
  };
}

class WithdrawalHistory {
  WithdrawalHistory.fromJson(Map<String,dynamic> json)
    : this._page(List.unmodifiable(reqItems(json,WithdrawalRecord.fromJson)),reqBool(json,'hasMore'));
  WithdrawalHistory._page(this.items,this.hasMore):nextOffset=items.length;
  const WithdrawalHistory._(this.items,this.hasMore,this.nextOffset);
  final List<WithdrawalRecord> items;
  final bool hasMore;
  final int nextOffset;
  bool get canLoadMore => hasMore && nextOffset > 0 && nextOffset <= 100000;
  WithdrawalHistory append(WithdrawalHistory page) {
    final byId={for(final item in items) item.id:item};
    for(final item in page.items){byId.putIfAbsent(item.id,()=>item);}
    return WithdrawalHistory._(List.unmodifiable(byId.values),
      page.hasMore && page.items.isNotEmpty,nextOffset+page.nextOffset);
  }
}

class WithdrawalData {
  const WithdrawalData(this.options,this.wallet,this.history);
  final WithdrawalOptions options;
  final WalletSnapshot wallet;
  final WithdrawalHistory history;
  static Future<WithdrawalData> load(InvestorApi api) async {
    final values=await Future.wait([api.withdrawalOptions(),api.wallet(),api.withdrawals()]);
    return WithdrawalData(WithdrawalOptions.fromJson(values[0]),
      WalletSnapshot.fromJson(values[1]),WithdrawalHistory.fromJson(values[2]));
  }
  bool get canRequest => options.enabled && !wallet.withdrawalRestricted && wallet.currency=='USD';
}

String validatedWithdrawalAmount(String input, WithdrawalData data) {
  final cents=centsFromUsd(input);
  final amount=BigInt.parse(cents);
  if (amount>BigInt.parse(data.options.maxAmountCents) ||
      amount>BigInt.parse(data.wallet.walletBalanceCents)) {
    throw const FormatException('Amount exceeds the available balance or request limit.');
  }
  return cents;
}

class WithdrawalIntent {
  const WithdrawalIntent(this.bankId,this.bankVersion,this.amountCents,this.key);
  final String bankId,amountCents,key;
  final int bankVersion;
  String encode()=>jsonEncode({'bankId':bankId,'bankVersion':bankVersion,'amountCents':amountCents,'key':key});
  factory WithdrawalIntent.decode(String raw) {
    final j=asMap(jsonDecode(raw));
    final result=WithdrawalIntent(reqString(j,'bankId'),reqInt(j,'bankVersion'),reqCents(j,'amountCents'),reqString(j,'key'));
    if(result.bankVersion<1 || !RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(result.amountCents) ||
        BigInt.parse(result.amountCents)>BigInt.from(1000000000) ||
        !RegExp(r'^[A-Za-z0-9_.:-]{1,100}$').hasMatch(result.key) ||
        !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(result.bankId)) {
      throw const FormatException('Invalid saved withdrawal');
    }
    return result;
  }
  bool matches(WithdrawalIntent other)=>encode()==other.encode();
}

abstract interface class WithdrawalStore {
  Future<WithdrawalIntent?> read(String account);
  Future<void> write(String account,WithdrawalIntent intent);
  Future<void> clear(String account);
}

class SecureWithdrawalStore implements WithdrawalStore {
  const SecureWithdrawalStore();
  static const _storage=FlutterSecureStorage();
  String _key(String account)=>'withdrawal:${Uri.encodeComponent(account)}';
  @override
  Future<WithdrawalIntent?> read(String account) async {
    final raw=await _storage.read(key:_key(account));
    return raw==null?null:WithdrawalIntent.decode(raw);
  }
  @override
  Future<void> write(String account,WithdrawalIntent intent)=>_storage.write(key:_key(account),value:intent.encode());
  @override
  Future<void> clear(String account)=>_storage.delete(key:_key(account));
}

class WithdrawalReceipt {
  WithdrawalReceipt.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'),status=reqString(json,'status'),replayed=reqBool(json,'replayed'),version=reqInt(json,'version') {
    if(id.isEmpty || version<1 || !const {'pending','review','approved','rejected','processing','paid','failed','cancelled'}.contains(status)) {
      throw const FormatException('Invalid withdrawal receipt');
    }
  }
  final String id,status;
  final bool replayed;
  final int version;
}
