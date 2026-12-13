import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/settlement/domain/completion.dart';
const id='11111111-1111-1111-1111-111111111111';
const other='22222222-2222-2222-2222-222222222222';
const journal='33333333-3333-3333-3333-333333333333';
void main(){
  test('effective amended budget validates matching revision and exact costs',(){
    final shipment={'id':id,'expected_goods_cost_cents':'100','steps':[{'id':other,'planned_cost_cents':'50','amendment_origin_id':null}]};
    final execution={'shipmentId':id,'planRevision':2,'steps':[{'id':other,'shipment_id':id,'status':'pending','effective_cost_cents':75,'amendment_origin_id':null}]};
    final amendment={'shipmentId':id,'planRevision':2,'effectivePlan':{'steps':[{'id':other,'costCents':'75'}]}};
    expect(verifiedEffectiveBudget(shipment,execution,amendment),BigInt.from(175));
    expect(()=>verifiedEffectiveBudget(shipment,execution,{...amendment,'planRevision':3}),throwsStateError);
    expect(()=>verifiedEffectiveBudget(shipment,execution,{...amendment,'effectivePlan':{'steps':[{'id':other,'costCents':'76'}]}}),throwsStateError);
  });
  test('effective budget accepts only zero cost on approved skipped step',(){
    final shipment={'id':id,'expected_goods_cost_cents':'100','steps':[{'id':other,'planned_cost_cents':'50'}]};
    final execution={'shipmentId':id,'planRevision':2,'steps':[{'id':other,'shipment_id':id,'status':'skipped','effective_cost_cents':0}]};
    final amendment={'shipmentId':id,'planRevision':2,'effectivePlan':{'steps':[{'id':other,'costCents':'0'}]}};
    expect(verifiedEffectiveBudget(shipment,execution,amendment),BigInt.from(100));
    expect(()=>verifiedEffectiveBudget(shipment,{...execution,'steps':[{'id':other,'shipment_id':id,'status':'skipped','effective_cost_cents':1}]},{...amendment,'effectivePlan':{'steps':[{'id':other,'costCents':'1'}]}}),throwsStateError);
  });
  test('original approved budget excludes amended added steps',(){
    expect(originalShipmentBudget({'expected_goods_cost_cents':'100','steps':[{'id':id,'planned_cost_cents':'50','amendment_origin_id':null},{'id':other,'planned_cost_cents':'900','amendment_origin_id':id}]}),BigInt.from(150));
  });
  test('approved skip requires server status and reason',(){
    expect(completionStepFinished({'status':'skipped','skip_reason':'Approved change'}),isTrue);
    expect(completionStepFinished({'status':'skipped','skip_reason':''}),isFalse);
    expect(completionStepFinished({'status':'done','verification_required':true}),isFalse);
  });
  test('collection label is not authoritative closure',(){
    final s=CompletionShipment(id:id,name:'Synthetic',stage:5,collectionStatus:'fully_paid',allStepsFinished:true);
    expect(s.collectionClosed,isFalse);
  });
  test('collection projection detects inconsistent amounts',(){
    final invoice={'status':'confirmed','expectedSaleCents':'100','invoiceAmountCents':'100','receivedCents':'100','approvedShortfallCents':'0','outstandingCents':'0','collectionStatus':'fully_paid'};
    expect(verifiedCollectionClosed({'sale':invoice,'collection':{...invoice,'collectionClosed':true}}),isTrue);
    expect(()=>verifiedCollectionClosed({'sale':invoice,'collection':{...invoice,'receivedCents':'99','collectionClosed':true}}),throwsStateError);
  });
  test('paid expense must match complete ledger-backed page',(){
    final row={'id':id,'status':'closed','paid_cents':'50','actual_amount_cents':'50','ledger_transaction_id':journal};
    expect(verifiedPaidExpenses({'paidCents':'50','hasMore':false,'items':[row]}),BigInt.from(50));
    expect(()=>verifiedPaidExpenses({'paidCents':'51','hasMore':false,'items':[row]}),throwsStateError);
    expect(()=>verifiedPaidExpenses({'paidCents':'50','hasMore':false,'items':[row,row]}),throwsStateError);
  });
  test('missing payment journal is rejected',(){
    expect(()=>verifiedPaidExpenses({'paidCents':'50','hasMore':false,'items':[{'id':id,'status':'closed','paid_cents':'50','actual_amount_cents':'50','ledger_transaction_id':null}]}),throwsStateError);
  });

  test('written-off collection closes without an invoice',(){
    final collection={'collectionStatus':'written_off','receivedCents':'0','collectionClosed':true};
    expect(verifiedCollectionClosed({'sale':null,'collection':collection}),isTrue);
    final invoice={'status':'confirmed','expectedSaleCents':'100','invoiceAmountCents':'100','receivedCents':'40','approvedShortfallCents':'0','outstandingCents':'60','collectionStatus':'partially_paid'};
    expect(verifiedCollectionClosed({'sale':invoice,'collection':collection}),isTrue);
    expect(()=>verifiedCollectionClosed({'sale':null,'collection':{...collection,'collectionClosed':false}}),throwsStateError);
    expect(()=>verifiedCollectionClosed({'sale':null,'collection':{...collection,'receivedCents':'1'}}),throwsStateError);
    expect(()=>verifiedCollectionClosed({'sale':null,'collection':{...collection,'invoiceAmountCents':'1'}}),throwsStateError);
  });
  test('escrow match uses server fields and rejects a matched mismatch',(){
    requireServerEscrowMatch(overrunExpected:'90',proceedsExpected:'90',overrunActual:'90',proceedsActual:'90',reconciliation:'matched');
    requireServerEscrowMatch(overrunExpected:'90',proceedsExpected:'90',overrunActual:null,proceedsActual:null,reconciliation:'mismatch');
    expect(()=>requireServerEscrowMatch(overrunExpected:'90',proceedsExpected:'100',overrunActual:'90',proceedsActual:'90',reconciliation:'mismatch'),throwsStateError);
    expect(()=>requireServerEscrowMatch(overrunExpected:'90',proceedsExpected:'90',overrunActual:'80',proceedsActual:'80',reconciliation:'matched'),throwsStateError);
  });
}
