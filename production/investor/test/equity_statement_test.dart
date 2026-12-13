import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/equity/data/equity_statement.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/models/records.dart';

String id(int n)=>'00000000-0000-0000-0000-${n.toString().padLeft(12,'0')}';
Map<String,dynamic> row(int n)=>{'id':id(n),'amount_cents':'9007199254740993','posted_at':'2026-12-10T00:00:00Z','ledger_transaction_id':id(999)};
Map<String,dynamic> page(List<Map<String,dynamic>> rows,{String? cursor,bool enabled=false})=>{'items':rows,'currency':'USD','nextCursor':cursor,'financialExecutionEnabled':enabled,'capitalStatementAvailable':false};
void main(){
 test('equity access requires affirmative server field and approved active party',(){
  const account=Account(id:'u',accountType:'customer',partyId:'p',permissions:[]);
  Party party({bool eligible=false,String status='active'})=>Party(id:'p',firstName:null,lastName:null,displayName:'Test',preferredLanguage:null,status:status,kycStatus:'approved',version:1,equityEligible:eligible);
  expect(AccessReady(account,party()).canAccessEquity,isFalse);
  expect(AccessReady(account,party(eligible:true)).canAccessEquity,isTrue);
  expect(AccessReady(account,party(eligible:true,status:'suspended')).canAccessEquity,isFalse);
 });
 test('exact cents and malformed protected rows',(){
  expect(EquityDistribution.fromJson(row(1)).amountCents,'9007199254740993');
  expect(()=>EquityDistribution.fromJson({...row(1),'ledger_transaction_id':''}),throwsFormatException);
  expect(()=>EquityDistribution.fromJson({...row(1),'posted_at':'not a time'}),throwsFormatException);
  expect(()=>EquityDistribution.fromJson({...row(1),'amount_cents':100}),throwsFormatException);
  expect(()=>EquityStatement.fromJson(page([row(1)],enabled:true)),throwsFormatException);
 });
 test('loaded distribution total is exact and remains a loaded-page measure',(){
  final first=EquityStatement.fromJson(page(List.generate(50,(i)=>row(100-i)),cursor:id(51)));
  final next=EquityStatement.fromJson(page([row(50),row(49)]));
  expect(first.loadedDistributionCents,'450359962737049650');
  expect(first.append(next).loadedDistributionCents,'468374361246531636');
  expect(first.items.length,50);
  expect(EquityStatement.fromJson(page([])).loadedDistributionCents,'0');
 });
 test('cursor order and overlapping pages are rejected',(){
  final first=EquityStatement.fromJson(page(List.generate(50,(i)=>row(100-i)),cursor:id(51)));
  final next=EquityStatement.fromJson(page([row(50),row(49)]));
  expect(first.append(next).items.length,52);
  expect(()=>first.append(EquityStatement.fromJson(page([row(51)]))),throwsFormatException);
  expect(()=>EquityStatement.fromJson(page([row(2),row(2)])),throwsFormatException);
  expect(()=>EquityStatement.fromJson(page([row(1),row(2)])),throwsFormatException);
  expect(()=>EquityStatement.fromJson(page([row(1)],cursor:id(1))),throwsFormatException);
 });
}
