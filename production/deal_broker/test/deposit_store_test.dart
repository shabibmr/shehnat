import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/funding/domain/funding.dart';
import 'package:shehnat_deal_broker/features/funding/data/secure_deposit_store.dart';
class FakeStorage implements DepositRecordStorage{
 final data=<String,String>{};
 @override Future<String?> read(String key)async=>data[key];
 @override Future<void> write(String key,String value)async{data[key]=value;}
}
const id='11111111-1111-1111-1111-111111111111',other='22222222-2222-2222-2222-222222222222';
DepositIntent intent(String key,{String actor=id})=>DepositIntent(actorId:actor,listingId:id,approvedVersionId:id,version:1,amountCents:'20000',key:key);
void main(){
 test('parallel reservation returns one original key',()async{
   final storage=FakeStorage(),a=SecureDepositIntentStore(storage),b=SecureDepositIntentStore(storage);
   final result=await Future.wait([a.reserve(intent('first')),b.reserve(intent('second'))]);
   expect(result[0].key,result[1].key);
   expect(await a.pending(other,id),isNull);
 });
 test('restart retains original intent and receipt prevents new payment',()async{
   final storage=FakeStorage(),a=SecureDepositIntentStore(storage);
   final original=await a.reserve(intent('first'));
   final b=SecureDepositIntentStore(storage);
   expect(sameDepositIntent((await b.pending(id,id))!,original),isTrue);
   await b.confirm(original,DepositReceipt.fromJson({'contributionId':id,'journalId':other,'replayed':false}));
   expect(await a.pending(id,id),isNull);
   expect((await a.confirmed(id,id))!.receipt.journalId,other);
   await expectLater(a.reserve(intent('second')),throwsStateError);
 });
 test('changed retry intent cannot match',()=>expect(sameDepositIntent(intent('first'),intent('second')),isFalse));
 test('secure keys meet backend format',(){
   final a=secureDepositKey(),b=secureDepositKey();
   expect(a,isNot(b));expect(a.length,lessThanOrEqualTo(100));
 });
}
