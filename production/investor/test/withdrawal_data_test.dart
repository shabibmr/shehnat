import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/models/records.dart';

void main(){
  final options=WithdrawalOptions.fromJson({'requestEnabled':true,'maxAmountCents':'1000000000','banks':[],'hasMoreBanks':false});
  final wallet=WalletSnapshot(currency:'USD',walletBalanceCents:'1000000',withdrawalHoldCents:'0',complianceHoldCents:'0',withdrawalRestricted:false,financialExecutionEnabled:false);
  final data=WithdrawalData(options,wallet,WithdrawalHistory.fromJson({'items':[],'hasMore':false}));
  test('independent gate and exact USD cents',(){
    expect(data.canRequest,isTrue);
    expect(validatedWithdrawalAmount('10.01',data),'1001');
    expect(()=>validatedWithdrawalAmount('10000.01',data),throwsFormatException);
    expect(()=>validatedWithdrawalAmount('0',data),throwsFormatException);
    expect(()=>validatedWithdrawalAmount('1.001',data),throwsFormatException);
  });
  test('history pagination advances by raw rows and deduplicates overlapping IDs',(){
    Map<String,dynamic> row(String id)=>{'id':id,'amount_cents':'1001','status':'pending',
      'hold_status':'active','created_at':'2026-01-01T00:00:00Z'};
    final first=WithdrawalHistory.fromJson({'items':[row('a'),row('b')],'hasMore':true});
    final second=WithdrawalHistory.fromJson({'items':[row('b'),row('c')],'hasMore':true});
    final combined=first.append(second);
    expect(combined.items.map((x)=>x.id),['a','b','c']);
    expect(combined.nextOffset,4);
    expect(combined.canLoadMore,isTrue);
    final last=combined.append(WithdrawalHistory.fromJson({'items':[],'hasMore':false}));
    expect(last.canLoadMore,isFalse);
    expect(last.items.length,3);
  });
  test('paid payout metadata requires consumed hold and complete recorded evidence',(){
    const journal='00000000-0000-4000-8000-000000000001';
    final row=<String,dynamic>{'id':'a','amount_cents':'1001','status':'paid',
      'hold_status':'consumed','created_at':'2026-01-01T00:00:00Z',
      'payout_journal_id':journal,'payout_sent_on':'2026-12-01',
      'payout_confirmed_at':'2026-12-02T00:00:00Z'};
    expect(WithdrawalRecord.fromJson(row).payoutJournalId,journal);
    expect(WithdrawalRecord.fromJson({...row,'payout_journal_id':null,
      'payout_sent_on':null,'payout_confirmed_at':null}).payoutJournalId,isNull);
    expect(()=>WithdrawalRecord.fromJson({...row,'status':'processing'}),throwsFormatException);
    expect(()=>WithdrawalRecord.fromJson({...row,'hold_status':'released'}),throwsFormatException);
    expect(()=>WithdrawalRecord.fromJson({...row,'payout_journal_id':'bad'}),throwsFormatException);
    expect(()=>WithdrawalRecord.fromJson({...row,'payout_confirmed_at':null}),throwsFormatException);
  });
  test('only a unique visible server preference is preselected; review still required',(){
    Map<String,dynamic> bank(String id,bool selected)=>{'id':id,'bank_name':'Bank',
      'account_last_four':'1234','version':1,'is_default':selected};
    WithdrawalOptions options(List<Map<String,dynamic>> banks)=>WithdrawalOptions.fromJson({
      'requestEnabled':true,'maxAmountCents':'1000000000','banks':banks,'hasMoreBanks':false});
    expect(options([bank('a',false),bank('b',true)]).preferredBank?.id,'b');
    expect(options([bank('a',true),bank('b',true)]).preferredBank,isNull);
    expect(options([bank('a',false)]).preferredBank,isNull);
  });
  test('withdrawal explanations require matching server status and hold',(){
    WithdrawalRecord record(String status,String hold)=>WithdrawalRecord.fromJson({
      'id':'w-1','amount_cents':'1001','status':status,'hold_status':hold,
      'created_at':'2026-01-01T00:00:00Z',
    });
    expect(record('approved','held').statusExplanation,contains('payment is not confirmed'));
    expect(record('processing','held').statusExplanation,contains('payment is not confirmed'));
    expect(record('paid','consumed').statusExplanation,contains('no payout journal is linked'));
    expect(record('failed','released').statusExplanation,contains('hold was released'));
    expect(record('rejected','released').statusExplanation,contains('hold was released'));
    expect(record('cancelled','released').statusExplanation,contains('hold was released'));
    expect(record('cancelled','held').statusExplanation,contains('cannot establish'));
    expect(record('paid','held').statusExplanation,contains('cannot establish'));
    expect(record('unknown','released').statusExplanation,contains('cannot establish'));
  });
  test('durable request retains exact bank version and amount',(){
    const intent=WithdrawalIntent('00000000-0000-0000-0000-000000000001',3,'1001','saved-key');
    expect(WithdrawalIntent.decode(intent.encode()).matches(intent),isTrue);
    expect(WithdrawalIntent.decode(intent.encode()).bankVersion,3);
  });
}
