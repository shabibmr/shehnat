import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/sales/domain/sales.dart';
import 'package:shehnat_deal_broker/features/sales/data/secure_sales_store.dart';
const id='11111111-1111-1111-1111-111111111111',other='22222222-2222-2222-2222-222222222222';
class FakeStorage implements SalesRecordStorage{
 final values=<String,String>{};
 @override Future<String?> read(String k)async=>values[k];
 @override Future<void> write(String k,String v)async{values[k]=v;}
}
SalesIntent intent(String key)=>SalesIntent(actorId:id,scopeId:id,kind:'receipt',targetId:other,key:key,body:{'amountCents':'100'});
void main(){
 test('reservation and persistent submission reference',()async{
   final storage=FakeStorage(),a=SecureSalesIntentStore(storage),b=SecureSalesIntentStore(storage);
   final r=await Future.wait([a.reserve(intent('one')),b.reserve(intent('two'))]);
   expect(sameSalesIntent(r.first,r.last),isTrue);
   await a.confirm(r.first,other);
   expect(await b.pending(id,id),isNull);expect((await b.submissions(id,id)).single.resultId,other);
   expect(await b.pending(other,id),isNull);
 });
 test('retry exact key and payload',()=>expect(sameSalesIntent(intent('a'),intent('b')),isFalse));
 test('nullable operational stage',()=>expect(SaleSnapshot.fromJson({'shipmentId':id,'operationalStage':null,'executionEnabled':false,'sale':null}).operationalStage,isNull));
}
