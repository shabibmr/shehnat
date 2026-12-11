import '../../domain/funding.dart';
sealed class FundingEvent{const FundingEvent();}
final class FundingLoad extends FundingEvent{const FundingLoad();}
final class FundingPay extends FundingEvent{const FundingPay(this.snapshot);final FundingSnapshot snapshot;}
final class FundingRetry extends FundingEvent{const FundingRetry(this.intent);final DepositIntent intent;}
