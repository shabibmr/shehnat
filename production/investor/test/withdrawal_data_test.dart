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
  test('withdrawal explanations require matching server status and hold',(){
    WithdrawalRecord record(String status,String hold)=>WithdrawalRecord.fromJson({
      'id':'w-1','amount_cents':'1001','status':status,'hold_status':hold,
      'created_at':'2026-01-01T00:00:00Z',
    });
    expect(record('approved','held').statusExplanation,contains('payment is not confirmed'));
    expect(record('processing','held').statusExplanation,contains('payment is not confirmed'));
    expect(record('paid','consumed').statusExplanation,contains('Payout confirmed by the server'));
    expect(record('failed','released').statusExplanation,contains('hold was released'));
    expect(record('rejected','released').statusExplanation,contains('hold was released'));
    expect(record('paid','held').statusExplanation,contains('cannot establish'));
    expect(record('unknown','released').statusExplanation,contains('cannot establish'));
  });
  test('durable request retains exact bank version and amount',(){
    const intent=WithdrawalIntent('00000000-0000-0000-0000-000000000001',3,'1001','saved-key');
    expect(WithdrawalIntent.decode(intent.encode()).matches(intent),isTrue);
    expect(WithdrawalIntent.decode(intent.encode()).bankVersion,3);
  });
}
