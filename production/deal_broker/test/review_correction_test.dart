import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/approvals/domain/listing_review.dart';
void main(){
 test('indicative capital rounds upward exactly',(){
   expect(indicativeCapital('100001','20.0000'),BigInt.from(20001));
 });
 test('percentage comparison is exact',(){
   expect(percentUnits('40.0001'),400001);
 });
 test('history pagination rejects changed listing version',(){
   const id='11111111-1111-1111-1111-111111111111';
   ListingLifecycle l(int v)=>ListingLifecycle.fromJson({'id':id,'status':'returned','version':v,'revision':1,'depositDeadline':null,'hasMore':false,'items':[]});
   expect(()=>appendHistory(l(1),[],l(2)),throwsStateError);
 });
}
