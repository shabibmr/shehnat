import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/wallet/domain/wallet.dart';
const id='11111111-1111-1111-1111-111111111111';
WalletBalance balance({bool enabled=true,bool restricted=false})=>WalletBalance.fromJson({
  'currency':'USD','walletBalanceCents':'1000','withdrawalHoldCents':'200','complianceHoldCents':'100',
  'withdrawalRestricted':restricted,'financialExecutionEnabled':enabled,'withdrawalRequestsEnabled':enabled});
void main(){
  test('separate holds are not deducted twice',(){
    expect(balance().canRequest(BigInt.from(1000)),isTrue);
    expect(balance().canRequest(BigInt.from(1001)),isFalse);
    expect(balance(enabled:false).canRequest(BigInt.one),isFalse);
    expect(balance(restricted:true).canRequest(BigInt.one),isFalse);
  });
  test('exact signed cents and withdrawal amount bounds',(){
    expect(walletMoney(BigInt.parse('-123456789012345678')),'-1234567890123456.78');
    expect(()=>WithdrawalIntent(actorId:id,partyId:id,bankId:id,amountCents:'1000000001',key:'key'),throwsFormatException);
    expect(()=>walletCents('1.5'),throwsFormatException);
  });
  test('unverified destination cannot be selected',(){
    expect(()=>VerifiedDestination(id:id,partyId:id,maskedLabel:'Bank •••• 1234',verified:false,active:true),throwsStateError);
  });
}
