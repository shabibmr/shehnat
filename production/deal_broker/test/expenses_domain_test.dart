import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/expenses/domain/expenses.dart';
const id='11111111-1111-1111-1111-111111111111';
ExpenseEvidence evidence()=>ExpenseEvidence(versionId:id,documentType:'expense_evidence',scanStatus:'clean');
void main(){
  test('exact signed formatting and no decimal cents',(){
    expect(expenseMoney(BigInt.parse('-123456789012345678')),'-1234567890123456.78');
    expect(()=>expenseCents('1.25'),throwsFormatException);
  });
  test('step association and scanned expense evidence required',(){
    expect(()=>ExpenseDraft(kind:'step',categoryId:id,description:'Synthetic',amountCents:'100',evidence:evidence()),throwsFormatException);
    expect(()=>ExpenseEvidence(versionId:id,documentType:'listing_evidence',scanStatus:'clean'),throwsStateError);
    expect(()=>ExpenseEvidence(versionId:id,documentType:'expense_evidence',scanStatus:'pending'),throwsStateError);
    expect(ExpenseDraft(kind:'unplanned',categoryId:id,description:'Synthetic',amountCents:'100',evidence:evidence()).toJson().containsKey('stepId'),isFalse);
  });
  test('approval does not mean paid',(){
    final row={'id':id,'expense_kind':'goods','description':'Synthetic','status':'approved','version':2,
      'planned_amount_cents':'1000','actual_amount_cents':'500','paid_cents':null,'ledger_transaction_id':null};
    expect(ExpenseRecord.fromJson(row).paymentConfirmed,isFalse);
    expect(ExpenseRecord.fromJson({...row,'status':'closed','paid_cents':'500','ledger_transaction_id':id}).paymentConfirmed,isTrue);
    expect(()=>ExpenseRecord.fromJson({...row,'paid_cents':'500','ledger_transaction_id':id}),throwsFormatException);
  });
}
