import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/withdrawal/data/bank_history.dart';

void main(){
  Map<String,dynamic> event(int n)=>{'id':'00000000-0000-4000-8000-${n.toString().padLeft(12,'0')}',
    'accountId':'00000000-0000-4000-8000-000000000001','currentBankName':'Synthetic',
    'currentLastFour':'1234','currentlyActive':false,'event':'bank_account.remove','version':2,
    'recordedAt':'2026-12-14T00:00:00Z'};
  test('archive includes inactive accounts and rejects repeating or malformed pages',(){
    final rows=List.generate(50,(i)=>event(100-i));
    final first=BankHistoryPage.fromJson({'items':rows,'nextCursor':rows.last['id']});
    final last=BankHistoryPage.fromJson({'items':[event(1)],'nextCursor':null});
    expect(first.append(last).items.length,51);
    expect(first.items.first.currentlyActive,isFalse);
    expect(()=>first.append(first),throwsFormatException);
    expect(()=>BankHistoryPage.fromJson({'items':[event(1)],'nextCursor':'bad'}),throwsFormatException);
    expect(()=>BankHistoryPage.fromJson({'items':[event(1),event(1)]}),throwsFormatException);
    expect(()=>ArchivedBankEvent.fromJson({...event(1),'event':'bank_account.view'}),throwsFormatException);
    expect(()=>ArchivedBankEvent.fromJson({...event(1),'currentLastFour':'123456789'}),throwsFormatException);
  });
}
