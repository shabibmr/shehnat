import '../../domain/wallet.dart';
final class WalletState{
 const WalletState({this.balance,this.rows=const [],this.pending,this.receipts=const [],this.hasMore=false,this.externalPayoutEnabled=false,this.storageReady=false,this.busy=false,this.uncertain=false});
 final WalletBalance? balance;final List<WithdrawalRecord> rows;final WithdrawalIntent? pending;final List<SavedWithdrawal> receipts;
 final bool hasMore,externalPayoutEnabled,storageReady,busy,uncertain;
}
