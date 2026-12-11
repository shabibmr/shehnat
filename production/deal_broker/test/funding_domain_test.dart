import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/funding/domain/funding.dart';
const id = '11111111-1111-1111-1111-111111111111';
FundingProgress progress({bool waived=false,String status='approved',String raised='0',String remaining='100000'}) =>
  FundingProgress.fromJson({'id':id,'status':status,'target_cents':'100000',
    'raised_cents':raised,'remaining_cents':remaining,'manager_deposit_cents':waived?'0':'20000',
    'deposit_waived':waived,'stand_in_cents':waived?'20000':null});
FundingSnapshot snapshot({bool enabled=true,bool restricted=false,bool waived=false,String balance='20000'}) =>
  FundingSnapshot(progress(waived:waived),FundingWallet.fromJson({'currency':'USD',
    'walletBalanceCents':balance,'withdrawalRestricted':restricted,'financialExecutionEnabled':enabled}),
    {'id':id,'version':2,'status':'approved','depositDeadline':'2027-01-01T00:00:00Z'},
    {'listing':{'id':id,'version':2,'status':'approved','approved_version_id':id}},
    loadedAt:DateTime.utc(2026,12,11));
void main() {
  test('exact amount and progress',() {
    expect(fundingMoney(BigInt.parse('123456789012345678')),'1234567890123456.78');
    expect(progress(raised:'50000',remaining:'50000').progress,0.5);
    expect(()=>progress(raised:'50000'),throwsFormatException);
    expect(progress(raised:'100000',remaining:'0').fullyRaised,isTrue);
  });
  test('deposit fails closed on waiver, gates, deadline, shortfall',() {
    final now=DateTime.utc(2026,12,11);
    expect(snapshot().canDeposit(now),isTrue);
    expect(snapshot(enabled:false).canDeposit(now),isFalse);
    expect(snapshot(restricted:true).canDeposit(now),isFalse);
    expect(snapshot(waived:true).canDeposit(now),isFalse);
    expect(snapshot(balance:'19999').canDeposit(now),isFalse);
    expect(snapshot().canDeposit(DateTime.utc(2027)),isFalse);
  });
  test('intent requires positive exact cents and valid key',() {
    expect(()=>DepositIntent(actorId:id,listingId:id,approvedVersionId:id,version:1,
      amountCents:'1.5',key:'retry'),throwsFormatException);
    expect(()=>DepositIntent(actorId:id,listingId:id,approvedVersionId:id,version:1,
      amountCents:'100',key:'bad key'),throwsFormatException);
  });
}
