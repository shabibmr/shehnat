import '../../domain/wallet.dart';
sealed class WalletEvent{const WalletEvent();}
final class WalletRefresh extends WalletEvent{const WalletRefresh();}
final class WalletMoreWithdrawals extends WalletEvent{const WalletMoreWithdrawals();}
final class WalletRequest extends WalletEvent{const WalletRequest(this.destination,this.amount);final VerifiedDestination destination;final String amount;}
final class WalletRetry extends WalletEvent{const WalletRetry(this.intent);final WithdrawalIntent intent;}
