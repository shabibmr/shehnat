import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/settlement/domain/completion.dart';
const id='11111111-1111-1111-1111-111111111111';
CompletionSummary summary({String reconciliation='matched',bool finished=true})=>CompletionSummary(
  listingId:id,reference:'Synthetic listing',status:'live',version:2,approvedRevisionId:id,
  expectedSales:BigInt.from(150000),plannedCost:BigInt.from(100000),confirmedSales:BigInt.from(80000),
  paidCosts:BigInt.from(90000),netCapital:BigInt.from(100000),reservedProceeds:BigInt.zero,
  reconciliation:reconciliation,shipments:[CompletionShipment(id:id,name:'Synthetic shipment',stage:5,
    collectionStatus:'fully_paid',collectionServerClosed:true,allStepsFinished:finished)],observedAt:DateTime.utc(2026,12,11));
void main(){
  test('gross cash loss and variance remain signed',(){
    final s=summary();expect(s.plannedGross,BigInt.from(50000));
    expect(s.observedGross,BigInt.from(-10000));expect(s.grossVariance,BigInt.from(-60000));
    expect(settlementMoney(s.observedGross),'-100.00');
  });
  test('even complete diagnostics do not establish settlement eligibility',(){
    expect(summary().diagnostics.single,contains('server verification'));
    expect(summary(reconciliation:'mismatch',finished:false).diagnostics.length,3);
  });
  test('exact minor units',(){
    expect(settlementMoney(BigInt.parse('123456789012345678')),'1234567890123456.78');
    expect(()=>settlementCents('1.2'),throwsFormatException);
  });
}
