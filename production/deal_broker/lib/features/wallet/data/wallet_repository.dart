import '../../../core/data/api_client.dart';
import '../domain/wallet.dart';
typedef WalletPost=Future<WalletJson> Function(String path,WalletJson body,{String? idempotencyKey});
abstract interface class WithdrawalIntentStore {
  Future<WithdrawalIntent?> pending(String actorId,String partyId);
  /// Atomically persist the proposed command or return the existing command.
  Future<WithdrawalIntent> reserve(WithdrawalIntent intent);
  Future<void> confirm(WithdrawalIntent intent,WithdrawalReceipt receipt);
  Future<List<SavedWithdrawal>> receipts(String actorId,String partyId);
}
final class WalletRepository {
  const WalletRepository(this.api,this.post,{required this.actorId,required this.partyId,
    required this.store,required this.newKey});
  final BrokerApiClient api;
  final WalletPost post;
  final String actorId,partyId;
  final WithdrawalIntentStore store;
  final String Function() newKey;
  bool get isCurrent=>api.session.isCurrent;
  Future<void> requireActor()async{
    final a=await api.get('/api/v1/me');
    if(!isCurrent||a['id']!=walletId(actorId)||a['partyId']!=walletId(partyId)||a['accountType']!='customer')throw StateError('Wallet scope changed');
  }
  Future<WalletBalance> balance()async{
    await requireActor();return WalletBalance.fromJson(await api.get('/api/v1/me/wallet'));
  }
  Future<TransactionPage> transactions({String? cursor,String? kind,String? direction,int limit=50})async{
    await requireActor();
    if(limit<1||limit>100||(direction!=null&&!const {'credit','debit'}.contains(direction))||
      (kind!=null&&(kind.trim().isEmpty||kind.length>100)))throw ArgumentError('Invalid filters');
    final q=Uri(queryParameters:{'limit':limit.toString(),if(cursor!=null)'before':walletId(cursor),
      if(kind!=null)'kind':kind,if(direction!=null)'direction':direction}).query;
    final page=TransactionPage.fromJson(await api.get('/api/v1/me/wallet/transactions?$q'));
    if(page.items.length>limit||(cursor!=null&&page.items.any((t)=>!cursorBefore(t.id,cursor)))||
      page.items.asMap().entries.any((e)=>e.key>0&&!cursorBefore(e.value.id,page.items[e.key-1].id))||
      page.items.any((t)=>(kind!=null&&t.kind!=kind)||(direction=='credit'&&t.amount<=BigInt.zero)||(direction=='debit'&&t.amount>=BigInt.zero)))throw StateError('Invalid cursor or filtered page');
    return page;
  }
  Future<WithdrawalPage> withdrawals({int offset=0})async{
    await requireActor();
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    final page=WithdrawalPage.fromJson(await api.get('/api/v1/me/withdrawals?offset=$offset'));
    if(page.items.any((r)=>r.partyId!=partyId))throw StateError('Unexpected withdrawal scope');
    return page;
  }
  Future<WithdrawalIntent?> pending()async{await requireActor();return store.pending(walletId(actorId),walletId(partyId));}
  Future<List<SavedWithdrawal>> receipts()async{await requireActor();return store.receipts(actorId,partyId);}
  Future<WithdrawalReceipt> request(VerifiedDestination destination,String amountCents)async{
    await requireActor();
    if(destination.partyId!=partyId||await pending()!=null)throw StateError('Destination or pending command unavailable');
    final fresh=await balance();
    if(!fresh.canRequest(walletCents(amountCents)))throw StateError('Withdrawal restricted or insufficient balance');
    final proposed=WithdrawalIntent(actorId:actorId,partyId:partyId,bankId:destination.id,
      amountCents:amountCents,key:newKey(),maskedLabel:destination.maskedLabel);
    final saved=await store.reserve(proposed);
    if(saved.actorId!=actorId||saved.partyId!=partyId||saved.bankId!=proposed.bankId||
      saved.amountCents!=amountCents||saved.key!=proposed.key)throw StateError('Existing command requires reconciliation');
    return _send(saved);
  }
  Future<WithdrawalReceipt> retry(WithdrawalIntent reviewed)async{
    await requireActor();
    final intent=await pending();
    if(intent==null||intent.actorId!=actorId||intent.partyId!=partyId||!sameWithdrawalIntent(intent,reviewed))throw StateError('No matching intent');
    return _send(intent);
  }
  Future<WithdrawalReceipt> _send(WithdrawalIntent intent)async{
    await requireActor();
    final result=WithdrawalReceipt.fromJson(await post('/api/v1/me/withdrawals',
      {'bankAccountId':intent.bankId,'amountCents':intent.amountCents},idempotencyKey:intent.key));
    await store.confirm(intent,result);
    return result;
  }
}
