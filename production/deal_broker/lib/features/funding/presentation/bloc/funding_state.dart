import '../../domain/funding.dart';
final class FundingState{
 const FundingState({this.snapshot,this.pending,this.confirmed,this.busy=false,this.uncertain=false,this.error=false,this.canWrite=false});
 final FundingSnapshot? snapshot;final DepositIntent? pending;final ConfirmedDeposit? confirmed;
 final bool busy,uncertain,error,canWrite;
}
