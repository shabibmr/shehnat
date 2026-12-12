import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/sales/domain/sales.dart';
const id='11111111-1111-1111-1111-111111111111';
const other='22222222-2222-2222-2222-222222222222';
void main(){
  test('exact signed money and valid dates',(){
    expect(salesMoney(BigInt.parse('-123456789012345678')),'-1234567890123456.78');
    expect(()=>salesAmount('1.25'),throwsFormatException);
    expect(()=>invoiceDay('2026-02-30'),throwsFormatException);
  });
  test('evidence must be clean and shipment scoped',(){
    final e=SalesEvidence(shipmentId:id,type:'sale_invoice',versionId:other,scanStatus:'clean');
    expect(()=>e.require(other,'sale_invoice'),throwsStateError);
    expect(()=>e.require(id,'sale_receipt'),throwsStateError);
    expect(()=>SalesEvidence(shipmentId:id,type:'sale_invoice',versionId:other,scanStatus:'pending'),throwsStateError);
  });
  test('receipt observation is not posted revenue',(){
    final r={'id':id,'status':'pending','version':1,'amount_cents':'100','posted_receipt_id':null};
    expect(ReceiptRecord.fromJson(r).posted,isFalse);
    expect(ReceiptRecord.fromJson({...r,'status':'confirmed','posted_receipt_id':other}).posted,isTrue);
    expect(()=>ReceiptRecord.fromJson({...r,'status':'confirmed'}),throwsFormatException);
  });
  test('partial collection and shortfall are distinct',(){
    final j={'id':id,'status':'confirmed','version':1,'invoiceAmountCents':'1000',
      'expectedSaleCents':'1100','receivedCents':'400','approvedShortfallCents':'100',
      'outstandingCents':'500','collectionStatus':'partially_paid'};
    final s=SaleRecord.fromJson(j);
    expect(s.outstanding,BigInt.from(500));expect(s.canSubmitReceipt,isFalse);
    expect(()=>SaleRecord.fromJson({...j,'outstandingCents':'600'}),throwsFormatException);
  });
}
