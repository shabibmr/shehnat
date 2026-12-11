import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/expenses/domain/expenses.dart';
import 'package:shehnat_deal_broker/features/expenses/data/secure_expense_store.dart';
const id='11111111-1111-1111-1111-111111111111';
class FakeStorage implements ExpenseRecordStorage{
 final data=<String,String>{};
 @override Future<String?> read(String k)async=>data[k];
 @override Future<void> write(String k,String v)async{data[k]=v;}
}
ExpenseIntent intent(String key)=>ExpenseIntent(actorId:id,shipmentId:id,key:key,draft:ExpenseDraft(kind:'goods',categoryId:id,description:'Synthetic',amountCents:'100',evidence:ExpenseEvidence(versionId:id,documentType:'expense_evidence',scanStatus:'clean')));
void main(){
 test('concurrent reservations preserve one key, confirmation retains receipt',()async{
   final storage=FakeStorage(),a=SecureExpenseIntentStore(storage),b=SecureExpenseIntentStore(storage);
   final results=await Future.wait([a.reserve(intent('one')),b.reserve(intent('two'))]);
   expect(sameExpenseIntent(results.first,results.last),isTrue);
   await a.confirm(results.first,ExpenseReceipt.fromJson({'id':id,'version':1,'status':'proposed','replayed':false}));
   expect(await b.pending(id,id),isNull);
   expect((await b.receipts(id,id)).single.receipt.id,id);
   final next=await b.reserve(intent('three'));expect(next.key,'three');
 });
 test('different retry keys do not match',()=>expect(sameExpenseIntent(intent('a'),intent('b')),isFalse));
 test('nullable escrow stays unknown',(){
   final s=OverrunSummary.fromJson({'listingId':id,'originalTargetCents':'100','initialCapitalCents':'0','overrunCapitalCents':'0','totalNetCapitalCents':'0','expectedEscrowCents':null,'actualEscrowCents':null,'reconciliationStatus':'mismatch','hasMore':false,'items':[]});
   expect(s.actualEscrow,isNull);
 });
}
