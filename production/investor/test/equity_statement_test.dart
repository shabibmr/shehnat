import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/equity/data/equity_statement.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/models/records.dart';

void main(){
 test('equity access requires affirmative server field and approved active party',(){
  const account=Account(id:'u',accountType:'customer',partyId:'p',permissions:[]);
  Party party({bool eligible=false,String status='active'})=>Party(id:'p',firstName:null,lastName:null,displayName:'Test',preferredLanguage:null,status:status,kycStatus:'approved',version:1,equityEligible:eligible);
  expect(AccessReady(account,party()).canAccessEquity,isFalse);
  expect(AccessReady(account,party(eligible:true)).canAccessEquity,isTrue);
  expect(AccessReady(account,party(eligible:true,status:'suspended')).canAccessEquity,isFalse);
 });
 test('posted distributions preserve exact cents and reject missing journal',(){
  Map<String,dynamic> row(String journal)=>{'id':'d','amount_cents':'9007199254740993','posted_at':'2026-12-10T00:00:00Z','ledger_transaction_id':journal};
  expect(EquityDistribution.fromJson(row('j')).amountCents,'9007199254740993');
  expect(()=>EquityDistribution.fromJson(row('')),throwsFormatException);
 });
}
