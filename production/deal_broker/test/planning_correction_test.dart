import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/planning/domain/listing_plan.dart';
void main(){
 test('aggregate sales may exceed individual shipment bound',(){
   final t=PlanTotals.fromServer({'target':'100000','sale':'1999999999998','cycle':5,'gross':'1999999899998'});
   expect(t.sale,BigInt.parse('1999999999998'));
   expect(()=>aggregateSales('20000000000000'),throwsFormatException);
 });
 test('server mismatch detects a different cycle or gross',(){
   final a=PlanTotals(BigInt.one,BigInt.from(2),1);
   expect(sameTotals(a,PlanTotals(BigInt.one,BigInt.from(2),2)),isFalse);
 });
 test('hydrate rejects non-draft or mismatched listing',(){
   expect(()=>hydratePlan('a',{'listing':{'id':'a','status':'live','version':1}},{}),throwsStateError);
 });
}
