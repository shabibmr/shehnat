import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/withdrawal/data/bank_account_data.dart';

void main(){
  Map<String,dynamic> event(String name,int version)=>{'event':name,'version':version,
    'recordedAt':'2026-12-14T00:00:00Z'};
  final bank=<String,dynamic>{'id':'bank-1','bankName':'Synthetic','accountHolderName':'Synthetic',
    'status':'pending','version':3};
  test('returned account and return history remain distinct from rejection',(){
    final row=OwnBankAccount.fromJson({...bank,'status':'returned','version':2,
      'verificationHistory':[event('bank_account.return',2),event('bank_account.add',1)]});
    expect(row.statusLabel,'Returned for correction');
    expect(row.verificationHistory.first.label,'Returned for correction');
  });
  test('owned recent verification events are version ordered and legacy list stays compatible',(){
    final row=OwnBankAccount.fromJson({...bank,'verificationHistory':[
      event('bank_account.resubmit',3),event('bank_account.reject',2),event('bank_account.add',1)],
      'verificationHistoryHasMore':false});
    expect(row.verificationHistory.map((e)=>e.label),
      ['Resubmitted for verification','Rejected','Submitted for verification']);
    expect(OwnBankAccount.fromJson(bank).verificationHistory,isEmpty);
    expect(()=>OwnBankAccount.fromJson({...bank,'verificationHistory':[
      event('bank_account.add',1),event('bank_account.reject',2)]}),throwsFormatException);
    expect(()=>OwnBankAccount.fromJson({...bank,'verificationHistory':[
      event('bank_account.verify',4)]}),throwsFormatException);
    expect(()=>OwnBankAccount.fromJson({...bank,'verificationHistory':[
      event('bank_account.view',3)]}),throwsFormatException);
    expect(()=>OwnBankAccount.fromJson({...bank,'verificationHistory':[],
      'verificationHistoryHasMore':true}),throwsFormatException);
  });
}
