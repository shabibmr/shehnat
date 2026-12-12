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
  test('withdrawal history appends and deduplicates using raw page offset',(){
    Map<String,dynamic> row(String id)=>{'id':id,'amount_cents':'1001','status':'pending',
      'hold_status':'active','created_at':'2026-12-10T00:00:00Z'};
    final first=WithdrawalHistory.fromJson({'items':[row('a')],'hasMore':true});
    final second=WithdrawalHistory.fromJson({'items':[row('a'),row('b')],'hasMore':false});
    final merged=first.append(second);
    expect(merged.items.map((item)=>item.id),['a','b']);
    expect(merged.nextOffset,3);
    expect(merged.hasMore,isFalse);
  });
  test('durable request retains exact bank version and amount',(){
    const intent=WithdrawalIntent('00000000-0000-0000-0000-000000000001',3,'1001','saved-key');
    expect(WithdrawalIntent.decode(intent.encode()).matches(intent),isTrue);
    expect(WithdrawalIntent.decode(intent.encode()).bankVersion,3);
  });
}
