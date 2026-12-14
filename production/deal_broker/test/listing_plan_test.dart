import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/planning/domain/listing_plan.dart';

const a='11111111-1111-1111-1111-111111111111';
const b='22222222-2222-2222-2222-222222222222';
PlannedShipment shipment(int start,{int stages=5})=>PlannedShipment(name:'Synthetic shipment',
  startDays:start,goodsCostCents:'100000',saleCents:'150000',
  items:[const PlannedItem(description:'Goods',quantity:'1.25',unit:'kg')],
  steps:[for(var i=1;i<=stages;i++)PlannedStep(name:'Step $i',ownerKind:'manager',
    durationDays:2,costCents:'1000',verificationRequired:true,stageNo:i)]);
ListingPlan plan(List<PlannedShipment> shipments,{String dest=b})=>ListingPlan(
  version:1,name:'Trade',categoryId:a,originCountryId:a,destinationCountryId:dest,
  managerCapitalPct:20,investorProfitPct:40,minimumInvestmentCents:'1000',
  financialRuleVersionId:a,buyerName:'Synthetic buyer',buyerCountryId:b,
  shipments:shipments,documentVersionIds:[]);
void main(){
  test('published Step options carry exact item and version; no publication authority',(){
    final item={'id':a,'templateId':b,'templateCode':'export','templateRevision':2,'templateName':'Export','sequence':1,'name':'Purchase','durationDays':2,'stageNo':1,'verificationRequired':true};
    final page={'items':[item],'offset':0,'hasMore':false,'publicationAuthority':false};
    final parsed=decodePublishedStepPage(page)!;
    expect(parsed.items.single.templateRevision,2);
    final row=parsed.items.single.toEditorStep();
    expect(row['templateItemId'],a);expect(row['costCents'],'');expect(row['preserveTemplatePin'],false);
    expect(()=>decodePublishedStepPage({...page,'publicationAuthority':true}),throwsFormatException);
    expect(()=>decodePublishedStepPage({...page,'items':[item,item]}),throwsFormatException);
  });
  test('pinned save read-back rejects silent removal or changed copied fields',(){
    final payload={'shipments':[{'steps':[{'name':'Purchase','durationDays':2,'stageNo':1,'verificationRequired':true,'templateItemId':a}]}]};
    final row={'sequence_no':1,'name':'Purchase','planned_duration_days':2,'stage_no':1,'verification_required':true,'template_item_id':a};
    Map<String,dynamic> detail(Map<String,dynamic> step)=>{'shipments':[{'shipment_number':1,'steps':[step]}]};
    expect(()=>requireSavedTemplatePins(payload,detail(row)),returnsNormally);
    expect(()=>requireSavedTemplatePins(payload,detail({...row,'template_item_id':null})),throwsStateError);
    expect(()=>requireSavedTemplatePins(payload,detail({...row,'template_item_id':b})),throwsStateError);
    expect(()=>requireSavedTemplatePins(payload,detail({...row,'planned_duration_days':3})),throwsStateError);
  });
  test('explicit template item survives Step serialization; malformed pin rejected',(){
    final pinned=PlannedStep(name:'Pinned',ownerKind:'manager',durationDays:2,costCents:'1000',verificationRequired:true,stageNo:1,templateItemId:a);
    expect(pinned.toJson()['templateItemId'],a);
    expect(shipment(0).steps.first.toJson().containsKey('templateItemId'),isFalse);
    expect(()=>PlannedStep(name:'Pinned',ownerKind:'manager',durationDays:2,costCents:'1000',verificationRequired:true,stageNo:1,templateItemId:'invalid').toJson(),throwsFormatException);
  });
  test('multi-shipment totals sum amounts but use longest cycle',(){
    final t=plan([shipment(0),shipment(3)]).estimate();
    expect(t.target,BigInt.from(210000));expect(t.sale,BigInt.from(300000));
    expect(t.gross,BigInt.from(90000));expect(t.cycle,13);
  });
  test('reject incomplete stage tags and same-country routes',(){
    expect(()=>plan([shipment(0,stages:4)]).toJson(),throwsFormatException);
    expect(()=>plan([shipment(0)],dest:a).toJson(),throwsFormatException);
  });
  test('negative profit remains negative and cents are exact',(){
    expect(usdMinorUnits(BigInt.from(-101)),'-1.01');
    expect(()=>planCents('1.1'),throwsFormatException);
  });
  test('reject inconsistent server totals and stale saves',(){
    final payload={'id':a,'version':3,'revision':1,'totals':{
      'target':'105000','sale':'150000','cycle':10,'gross':'45000'}};
    expect(()=>SavedPlan.fromJson(a,1,payload),throwsStateError);
    expect(()=>PlanTotals.fromServer({'target':'105000','sale':'150000','cycle':10,'gross':'0'}),throwsFormatException);
  });
}
