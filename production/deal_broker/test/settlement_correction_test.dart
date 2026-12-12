import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/settlement/domain/completion.dart';
const id='11111111-1111-1111-1111-111111111111';
void main(){
 test('confirmed collection labels cannot override server closure flag',(){
   final s=CompletionShipment(id:id,name:'Synthetic',stage:5,collectionStatus:'fully_paid',allStepsFinished:true,collectionServerClosed:false);
   expect(s.collectionClosed,isFalse);
 });
 test('unknown obligation statuses fail closed in diagnostics',(){
   expect(unresolvedRows({'items':[{'status':'closed'},{'status':'approved'},{'status':'future_unknown'}]},{'closed','rejected'}),2);
 });
 test('missing escrow is not zero',()=>expect(optionalSettlementCents(null,signed:true),isNull));
 test('signed escrow and exact comparisons',(){
   expect(optionalSettlementCents('-100',signed:true),BigInt.from(-100));
   expect(sameFields({'version':1},{'version':2},['version']),isFalse);
 });
}
