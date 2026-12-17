import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/expenses/data/expense_evidence_contract.dart';
import 'package:shehnat_deal_broker/features/expenses/domain/expenses.dart';

const id='11111111-1111-1111-1111-111111111111';
const other='22222222-2222-2222-2222-222222222222';
ExpenseJson detail(String cost,{bool duplicate=false})=>{'listing':{'id':id,'approved_version_id':other,'status':'live'},'plan':{'id':other},'shipments':[{'id':id,'expected_goods_cost_cents':cost,'steps':[{'id':other,'planned_cost_cents':'50','name':'Step'},if(duplicate){'id':other,'planned_cost_cents':'50','name':'Step'}]}]};
ExpenseJson row(int version)=>{'id':id,'expense_id':id,'shipment_id':id,'evidence_version_id':other,'version':version,'status':'proposed','reason':'Synthetic','decision_reason':null,'created_at':'2026-12-13T00:00:00Z','amount_cents':'100','budget_excess_cents':'50','shortfall_cents':'25','proceeds_cents':'25','contribution_id':null,'journal_id':null};
void main(){
  test('approved budget revision comparison includes exact amounts',(){
    final a=ExpensePlan.fromDetail(id,id,detail('100'));
    expect(a.sameBudget(ExpensePlan.fromDetail(id,id,detail('100'))),isTrue);
    expect(a.sameBudget(ExpensePlan.fromDetail(id,id,detail('101'))),isFalse);
    expect(()=>ExpensePlan.fromDetail(id,id,detail('100',duplicate:true)),throwsStateError);
  });
  test('original budget excludes live-added steps and detects changed origin',(){
    final d=detail('100');
    final steps=d['shipments'][0]['steps'] as List;
    steps.add({'id':id,'planned_cost_cents':'20','name':'Added','amendment_origin_id':other});
    final before=ExpensePlan.fromDetail(id,id,d);
    expect(before.total,BigInt.from(170));
    expect(before.originalTotal,BigInt.from(150));
    steps.removeLast();
    steps.add({'id':id,'planned_cost_cents':'20','name':'Added'});
    expect(before.sameBudget(ExpensePlan.fromDetail(id,id,d)),isFalse);
  });
  test('overrun record comparison detects changed revision',(){
    final a=OverrunRecord.fromJson(row(1));
    expect(a.sameRecord(OverrunRecord.fromJson(row(1))),isTrue);
    expect(a.sameRecord(OverrunRecord.fromJson(row(2))),isFalse);
  });
  test('expense evidence preparation requires matching signatures',(){
    final pdf=Uint8List.fromList([37,80,68,70,45]);
    expect(expenseEvidencePayload('test.pdf',pdf)['documentType'],'expense_evidence');
    expect(()=>expenseEvidencePayload('test.png',pdf),throwsFormatException);
    expect(()=>expenseEvidencePayload('../test.pdf',pdf),throwsFormatException);
  });
  test('expense evidence requires exact clean receipt identifiers',(){
    final receipt={'documentId':id,'documentVersionId':other,'scanStatus':'clean'};
    expect(ExpenseEvidenceReceipt.fromJson(receipt).evidence.versionId,other);
    expect(()=>ExpenseEvidenceReceipt.fromJson({...receipt,'scanStatus':'pending'}),throwsStateError);
    expect(()=>ExpenseEvidenceReceipt.fromJson({...receipt,'documentId':'bad'}),throwsFormatException);
  });
}
