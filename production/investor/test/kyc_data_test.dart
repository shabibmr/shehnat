import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_data.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/registration/legal_documents.dart';

KycSnapshot snapshot({String status='draft',bool ready=true}) => KycSnapshot([
 KycApplication(id:'app',applicationType:'identity_kyc',status:status,currentRevision:0,version:1)
],const [KycCountry('ae','UAE')],LegalDocuments(const [
 LegalDocument(id:'terms',code:'terms_of_service',title:'Terms',body:'Synthetic',revision:2,accepted:false),
 LegalDocument(id:'privacy',code:'privacy_notice',title:'Privacy',body:'Synthetic',revision:3,accepted:false)
],ready),{});
KycDraft draft({String dob='1990-01-01',String mobile='+971501234567',String expiry='2099-01-01'}) => KycDraft({
 'firstName':'Test','lastName':'Investor','mobile':mobile,'dateOfBirth':dob,
 'line1':'Test address','city':'Dubai','occupation':'Engineer','sourceOfFunds':'Salary','idNumber':'Synthetic','idExpiryDate':expiry
},'ae','ae','passport');
const evidence={'photo_id':KycEvidence('photo_id','photo','id.pdf'),'proof_of_address':KycEvidence('proof_of_address','address','address.pdf')};
void main(){
 test('exact consent and evidence versions are included in atomic payload',(){
  final payload=draft().payload(snapshot(),evidence,{'terms','privacy'});
  expect(payload['legalDocumentIds'],unorderedEquals(['terms','privacy']));
  expect(payload['documentVersionIds'],['photo','address']);
  expect(payload['acknowledged'],true);
  expect(payload['version'],1);
 });
 test('stale or missing legal consent fails closed',(){
  expect(()=>draft().payload(snapshot(),evidence,{'old','privacy'}),throwsStateError);
  expect(()=>draft().payload(snapshot(ready:false),evidence,{'terms','privacy'}),throwsStateError);
 });
 test('a missing or overlong field is named',(){
  final fields=draft().fields;
  String? check(Map<String,String> changed)=>
    KycDraft({...fields,...changed},'ae','ae','passport').validate(snapshot(),DateTime(2026,12,10));
  expect(check({'city':' '}),'Check these fields: City.');
  expect(check({'mobile':'','firstName':'','dateOfBirth':''}),
    'Check these fields: First name, Date of birth, Mobile number.');
  expect(check({'line2':'x'*251}),'Check these fields: Address line 2.');
 });
 test('invalid date and phone are rejected',(){
  expect(draft(dob:'2020-01-01').validate(snapshot(),DateTime(2026,12,10)),isNotNull);
  expect(draft(dob:'1990-02-31').validate(snapshot(),DateTime(2026,12,10)),isNotNull);
  expect(draft(mobile:'123').validate(snapshot(),DateTime(2026,12,10)),isNotNull);
 });
 test('the ID must have a real expiry date that has not passed',(){
  final today=DateTime(2026,12,10,18);
  for(final bad in ['','2027-02-31','10/12/2027','2026-12-09']) {
    expect(draft(expiry:bad).validate(snapshot(),today),isNotNull,reason:bad);
  }
  expect(draft(expiry:'2026-12-10').validate(snapshot(),today),isNull);
  expect(draft().payload(snapshot(),evidence,{'terms','privacy'})['idExpiryDate'],'2099-01-01');
 });
 test('missing evidence and rejected application cannot submit',(){
  expect(()=>draft().payload(snapshot(),{}, {'terms','privacy'}),throwsStateError);
  expect(()=>draft().payload(snapshot(status:'rejected'),evidence,{'terms','privacy'}),throwsStateError);
  expect(draft().payload(snapshot(status:'returned'),evidence,{'terms','privacy'})['version'],1);
 });
}
