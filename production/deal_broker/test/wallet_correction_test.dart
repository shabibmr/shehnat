import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/wallet/domain/wallet.dart';
import 'package:shehnat_deal_broker/features/wallet/data/secure_withdrawal_store.dart';
const id='11111111-1111-1111-1111-111111111111',other='22222222-2222-2222-2222-222222222222';
class FakeStorage implements WithdrawalRecordStorage{
 final values=<String,String>{};
 @override Future<String?> read(String k)async=>values[k];
 @override Future<void> write(String k,String v)async{values[k]=v;}
}
WithdrawalIntent intent(String key)=>WithdrawalIntent(actorId:id,partyId:id,bankId:other,amountCents:'100',key:key);
void main(){
 test('internal funding never enables withdrawal requests',(){
   final b=WalletBalance.fromJson({'currency':'USD','walletBalanceCents':'1000','withdrawalHoldCents':'0','complianceHoldCents':'0','withdrawalRestricted':false,'financialExecutionEnabled':true});
   expect(b.withdrawalGateKnown,isFalse);expect(b.canRequest(BigInt.one),isFalse);
 });
 test('single isolate reservation retains exact key and saved receipt',()async{
   final storage=FakeStorage(),a=SecureWithdrawalIntentStore(storage),b=SecureWithdrawalIntentStore(storage);
   final results=await Future.wait([a.reserve(intent('one')),b.reserve(intent('two'))]);
   expect(sameWithdrawalIntent(results.first,results.last),isTrue);
   await a.confirm(results.first,WithdrawalReceipt.fromJson({'id':other,'status':'pending','version':1,'replayed':false}));
   expect(await b.pending(id,id),isNull);expect((await b.receipts(id,id)).single.receipt.id,other);
   expect(await b.pending(other,id),isNull);
 });
 test('different confirmed intent cannot retry',()=>expect(sameWithdrawalIntent(intent('a'),intent('b')),isFalse));
 test('UUID order is descending, not date order',(){expect(cursorBefore(id,other),isTrue);expect(cursorBefore(other,id),isFalse);});
}
