typedef PlanJson = Map<String, dynamic>;

String planId(Object? id) {
  if (id is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(id)) {
    throw const FormatException('Invalid identifier');
  }
  return id;
}

String planText(Object? value, int limit) {
  if (value is! String || value.trim().isEmpty || value.trim().length > limit) {
    throw const FormatException('Invalid text field');
  }
  return value.trim();
}

int planInt(Object? value, int min, int max) {
  if (value is! int || value < min || value > max) throw const FormatException('Invalid integer');
  return value;
}

BigInt planCents(Object? value, {bool positive = false}) {
  if (value is! String || !RegExp(r'^(0|[1-9][0-9]{0,11})$').hasMatch(value)) {
    throw const FormatException('Use integer minor units');
  }
  final n = BigInt.parse(value);
  if (positive && n == BigInt.zero) throw const FormatException('Amount must be positive');
  return n;
}

String usdMinorUnits(BigInt value) {
  final magnitude = value.abs();
  return '${value.isNegative ? '-' : ''}${magnitude ~/ BigInt.from(100)}.${(magnitude % BigInt.from(100)).toString().padLeft(2,'0')}';
}

final class ProductOption {
  ProductOption.fromJson(PlanJson j) : id=planId(j['id']), name=j['name'] as String,
    grade=j['grade'] as String?, unit=j['unit'] as String;
  final String id, name, unit;
  final String? grade;
  String get label => grade==null?name:'$name · $grade';
}

final class ProductPage {
  ProductPage(List<ProductOption> items, this.hasMore) : items=List.unmodifiable(items);
  final List<ProductOption> items;
  final bool hasMore;
}

final class PortOption {
  PortOption.fromJson(PlanJson j) : id=planId(j['id']), name=j['name'] as String, code=j['code'] as String;
  final String id, name, code;
  String get label => '$name ($code)';
}

final class PlannedItem {
  const PlannedItem({required this.description, required this.quantity, required this.unit, this.productId});
  final String description, quantity, unit;
  final String? productId;
  PlanJson toJson() {
    if (!RegExp(r'^[0-9]{1,12}(\.[0-9]{1,6})?$').hasMatch(quantity) ||
        BigInt.parse(quantity.replaceAll('.', '')) == BigInt.zero) {
      throw const FormatException('Quantity must be positive');
    }
    return {'description': planText(description, 300), 'quantity': quantity, 'unit': planText(unit, 40),
      if (productId != null) 'productId': planId(productId)};
  }
}

final class PlannedStep {
  PlannedStep({required this.name, required this.ownerKind, required this.durationDays,
    required this.costCents, required this.verificationRequired, this.stageNo, this.templateItemId,
    List<String> requiredDocuments = const []}) : requiredDocuments = List.unmodifiable(requiredDocuments);
  final String name, ownerKind, costCents;
  final int durationDays;
  final int? stageNo;
  final String? templateItemId;
  final bool verificationRequired;
  final List<String> requiredDocuments;
  PlanJson toJson() {
    if (!const {'manager','operations'}.contains(ownerKind) ||
        requiredDocuments.length > 20 || requiredDocuments.toSet().length != requiredDocuments.length) {
      throw const FormatException('Invalid step owner or evidence');
    }
    return {'name': planText(name,200), 'ownerKind': ownerKind,
      'durationDays': planInt(durationDays,0,365), 'costCents': planCents(costCents).toString(),
      if (stageNo != null) 'stageNo': planInt(stageNo,1,5),
      if (templateItemId != null) 'templateItemId': planId(templateItemId),
      'verificationRequired': verificationRequired,
      'requiredDocuments': requiredDocuments.map((d) => planText(d,100)).toList()};
  }
}

final class PlannedShipment {
  PlannedShipment({required this.name, required this.startDays, required this.goodsCostCents,
    required this.saleCents, required List<PlannedItem> items, required List<PlannedStep> steps,
    this.containerDescription}) : items = List.unmodifiable(items), steps = List.unmodifiable(steps);
  final String name, goodsCostCents, saleCents;
  final String? containerDescription;
  final int startDays;
  final List<PlannedItem> items;
  final List<PlannedStep> steps;
  PlanJson toJson() {
    if (items.isEmpty || items.length > 100 || steps.length < 5 || steps.length > 100 ||
        !steps.map((s) => s.stageNo).toSet().containsAll({1,2,3,4,5})) {
      throw const FormatException('Each shipment requires items and all five stage tags');
    }
    return {'name':planText(name,200), 'startDays':planInt(startDays,0,365),
      'goodsCostCents':planCents(goodsCostCents,positive:true).toString(),
      'saleCents':planCents(saleCents,positive:true).toString(),
      if (containerDescription != null) 'containerDescription':planText(containerDescription,200),
      'items':items.map((i)=>i.toJson()).toList(), 'steps':steps.map((s)=>s.toJson()).toList()};
  }
}

final class PlanTotals {
  const PlanTotals(this.target,this.sale,this.cycle);
  final BigInt target,sale;
  final int cycle;
  BigInt get gross => sale-target;
  factory PlanTotals.fromServer(PlanJson json) {
    final totals = PlanTotals(planCents(json['target'],positive:true),
      aggregateSales(json['sale']),planInt(json['cycle'],1,365));
    if (json['gross'] != totals.gross.toString()) throw const FormatException('Inconsistent server totals');
    return totals;
  }
}

final class ListingPlan {
  ListingPlan({required this.version, required this.name, required this.categoryId,
    required this.originCountryId, required this.destinationCountryId,
    required this.managerCapitalPct, required this.investorProfitPct,
    required this.minimumInvestmentCents, required this.financialRuleVersionId,
    required this.buyerName, required this.buyerCountryId,
    required List<PlannedShipment> shipments, required List<String> documentVersionIds,
    this.loadingPortId, this.dischargePortId})
      : shipments = List.unmodifiable(shipments), documentVersionIds = List.unmodifiable(documentVersionIds);
  final int version, managerCapitalPct, investorProfitPct;
  final String name, categoryId, originCountryId, destinationCountryId,
    minimumInvestmentCents, financialRuleVersionId, buyerName, buyerCountryId;
  final List<PlannedShipment> shipments;
  final List<String> documentVersionIds;
  final String? loadingPortId, dischargePortId;

  PlanTotals estimate() {
    if (shipments.isEmpty || shipments.length>20) throw const FormatException('Plan requires 1–20 shipments');
    var target=BigInt.zero, sale=BigInt.zero, cycle=0;
    for (final sh in shipments) {
      sh.toJson();
      target+=planCents(sh.goodsCostCents,positive:true);
      sale+=planCents(sh.saleCents,positive:true);
      var duration=sh.startDays;
      for (final step in sh.steps) {
        target+=planCents(step.costCents);
        duration+=step.durationDays;
      }
      if (duration>cycle) cycle=duration;
    }
    final min=planCents(minimumInvestmentCents,positive:true);
    if(target<BigInt.from(100000)||target>BigInt.from(1000000000)||min>target||cycle<1||cycle>365) {
      throw const FormatException('Plan totals outside permitted range');
    }
    return PlanTotals(target,sale,cycle);
  }

  PlanJson toJson() {
    estimate();
    if (originCountryId.toLowerCase()==destinationCountryId.toLowerCase() ||
        documentVersionIds.length>20 ||
        documentVersionIds.map((id)=>id.toLowerCase()).toSet().length!=documentVersionIds.length) {
      throw const FormatException('Invalid trade route or duplicate evidence');
    }
    return {'version':planInt(version,1,2147483647), 'name':planText(name,200),
      'categoryId':planId(categoryId), 'originCountryId':planId(originCountryId),
      'destinationCountryId':planId(destinationCountryId),
      'managerCapitalPct':planInt(managerCapitalPct,20,90),
      'investorProfitPct':planInt(investorProfitPct,40,95),
      'minimumInvestmentCents':planCents(minimumInvestmentCents,positive:true).toString(),
      'financialRuleVersionId':planId(financialRuleVersionId),
      'buyerName':planText(buyerName,200), 'buyerCountryId':planId(buyerCountryId),
      if (loadingPortId != null) 'loadingPortId':planId(loadingPortId),
      if (dischargePortId != null) 'dischargePortId':planId(dischargePortId),
      'shipments':shipments.map((s)=>s.toJson()).toList(),
      'documentVersionIds':documentVersionIds.map(planId).toList()};
  }
}

final class SavedPlan {
  SavedPlan.fromJson(this.id, int priorVersion, PlanJson result)
      : version=planInt(result['version'],1,2147483647),
        revision=planInt(result['revision'],1,2147483647),
        totals=PlanTotals.fromServer(Map<String,dynamic>.from(result['totals'] as Map)) {
    if(result['id']!=id||version!=priorVersion+1) throw StateError('Save not confirmed');
  }
  factory SavedPlan.fromDetail(String id,PlanJson detail) {
    final listing=detail['listing'],plan=detail['plan'];
    if(listing is! Map||listing['id']!=id||listing['status']!='draft'||plan is! Map){
      throw StateError('Saved draft unavailable');
    }
    final version=planInt(listing['version'],1,2147483647);
    final revision=planInt(listing['current_revision'],1,2147483647);
    if(plan['revision']!=revision)throw StateError('Saved revision changed');
    final target=planCents(plan['funding_target_cents'],positive:true);
    final sale=aggregateSales(plan['expected_sale_cents']);
    return SavedPlan.fromJson(id,version-1,{'id':id,'version':version,'revision':revision,'totals':{
      'target':target.toString(),'sale':sale.toString(),'cycle':plan['cycle_days'],'gross':(sale-target).toString(),
    }});
  }
  final String id;
  final int version,revision;
  final PlanTotals totals;
}

BigInt aggregateSales(Object? v){
  if(v is! String||!RegExp(r'^[1-9][0-9]{0,13}$').hasMatch(v))throw const FormatException('Invalid aggregate sales');
  final n=BigInt.parse(v);
  if(n>BigInt.from(20)*BigInt.parse('999999999999'))throw const FormatException('Aggregate exceeds shipment limit');
  return n;
}
bool sameTotals(PlanTotals a,PlanTotals b)=>a.target==b.target&&a.sale==b.sale&&a.cycle==b.cycle;
int storedInt(Object? v){if(v is int)return v;if(v is String)return int.parse(v);throw const FormatException('Invalid integer');}
String storedPercent(Object? v){
  final s=v.toString();
  if(!RegExp(r'^[0-9]+(?:[.]0+)?$').hasMatch(s))throw const FormatException('Unsupported fractional terms');
  return s.split('.').first;
}
/// Refuse an atomic replacement when the current revision contains information
/// that the broker write schema cannot faithfully preserve.
void requireEditablePlanShape(PlanJson detail) {
  final plan=detail['plan'];
  if(plan==null)return;
  if(plan is! Map||plan['product_certificate']!=null)throw StateError('Unsupported saved certificate');
  final terms=plan['terms_snapshot'];
  if(terms is! Map||terms['source']!='manager_draft'||terms['planVersion']!=1||terms.length!=2){
    throw StateError('Unsupported saved terms metadata');
  }
  final parties=(detail['parties'] as List).cast<Map>();
  if(parties.length!=2||parties.where((p)=>p['role_code']=='buyer').length!=1||
      parties.where((p)=>p['role_code']=='manager').length!=1){
    throw StateError('Unsupported counterparties');
  }
  for(final sh in (detail['shipments'] as List).cast<Map>()){
    for(final step in (sh['steps'] as List).cast<Map>()){
      if(step['template_item_id']!=null)planId(step['template_item_id']);
      if(step['owner_user_id']!=null||
          (step['requirements'] as List).cast<Map>().any((r)=>r['required']!=true)){
        throw StateError('Unsupported saved step metadata');
      }
    }
  }
  if((detail['evidence'] as List).cast<Map>().any((e)=>e['purpose']!='listing_evidence')){
    throw StateError('Unsupported evidence purpose');
  }
}
/// Reconstruct only the supported write schema. Reject unsupported evidence
/// requirements rather than silently changing their semantics.
PlanJson hydratePlan(String id,PlanJson detail,PlanJson basics){
  final l=detail['listing'] as Map;
  if(l['id']!=id||l['status']!='draft')throw StateError('Draft unavailable');
  final version=planInt(l['version'],1,2147483647),p=detail['plan'];
  final result=<String,dynamic>{'version':version,...basics};
  if(p==null){return {...result,'managerCapitalPct':'','investorProfitPct':'','minimumInvestmentCents':'',
    'financialRuleVersionId':null,'shipments':<PlanJson>[],'documentVersionIds':<String>[]};}
  final shipments=<PlanJson>[];
  for(final sh in (detail['shipments'] as List).cast<Map>()){
    final steps=<PlanJson>[];
    for(final st in (sh['steps'] as List).cast<Map>()){
      final req=(st['requirements'] as List).cast<Map>();
      if(req.any((r)=>r['required']!=true))throw StateError('Unsupported optional evidence requirement');
      steps.add({'name':st['name'],'ownerKind':st['owner_kind'],'durationDays':st['planned_duration_days'].toString(),
        'costCents':st['planned_cost_cents'],'stageNo':st['stage_no'],'templateItemId':st['template_item_id']==null?null:planId(st['template_item_id']),'preserveTemplatePin':st['template_item_id']!=null,'verificationRequired':st['verification_required'],
        'requiredDocuments':req.map((r)=>r['document_type'] as String).join(', ')});
    }
    shipments.add({'name':sh['name'],'startDays':sh['planned_start_days'].toString(),'goodsCostCents':sh['expected_goods_cost_cents'],
      'saleCents':sh['expected_sale_cents'],'containerDescription':sh['container_description']??'',
      'items':(sh['items'] as List).cast<Map>().map((i)=><String,dynamic>{'description':i['description'],'quantity':i['quantity'].toString(),'unit':i['unit'],
        if(i['product_id']!=null)'productId':planId(i['product_id'])}).toList(),
      'steps':steps});
  }
  // A saved port is kept only while its country still matches the route.
  for(final port in const [('loading','originCountryId','origin_country_id'),('discharge','destinationCountryId','destination_country_id')]){
    final saved=p['${port.$1}_port_id'];
    if(saved!=null&&'${p[port.$3]}'.toLowerCase()=='${basics[port.$2]}'.toLowerCase()){
      result['${port.$1}PortId']=planId(saved);
      result['${port.$1}PortName']=p['${port.$1}_port_name'];
    }
  }
  return {...result,'managerCapitalPct':storedPercent(p['manager_capital_pct']),'investorProfitPct':storedPercent(p['investor_profit_pct']),
    'minimumInvestmentCents':p['minimum_investment_cents'],'financialRuleVersionId':p['financial_rule_version_id'],
    'shipments':shipments,'documentVersionIds':(detail['evidence'] as List).cast<Map>().map((e)=>planId(e['document_version_id'])).toList()};
}
ListingPlan parseEditor(PlanJson j)=>ListingPlan(version:j['version'] as int,name:j['name'] as String,
  categoryId:planId(j['categoryId']),originCountryId:planId(j['originCountryId']),destinationCountryId:planId(j['destinationCountryId']),
  managerCapitalPct:storedInt(j['managerCapitalPct']),investorProfitPct:storedInt(j['investorProfitPct']),
  minimumInvestmentCents:j['minimumInvestmentCents'] as String,financialRuleVersionId:planId(j['financialRuleVersionId']),
  buyerName:j['buyerName'] as String,buyerCountryId:planId(j['buyerCountryId']),
  documentVersionIds:List<String>.from(j['documentVersionIds'] as List),
  loadingPortId:j['loadingPortId'] as String?,dischargePortId:j['dischargePortId'] as String?,
  shipments:(j['shipments'] as List).cast<Map>().map((s)=>PlannedShipment(name:s['name'] as String,
    startDays:storedInt(s['startDays']),goodsCostCents:s['goodsCostCents'] as String,saleCents:s['saleCents'] as String,
    containerDescription:(s['containerDescription'] as String).trim().isEmpty?null:s['containerDescription'] as String,
    items:(s['items'] as List).cast<Map>().map((i)=>PlannedItem(description:i['description'] as String,quantity:i['quantity'] as String,unit:i['unit'] as String,productId:i['productId'] as String?)).toList(),
    steps:(s['steps'] as List).cast<Map>().map((t)=>PlannedStep(name:t['name'] as String,ownerKind:t['ownerKind'] as String,
      durationDays:storedInt(t['durationDays']),costCents:t['costCents'] as String,stageNo:t['stageNo'] as int?,
      templateItemId:t['templateItemId']==null?null:planId(t['templateItemId']),
      verificationRequired:t['verificationRequired'] as bool,requiredDocuments:(t['requiredDocuments'] as String).split(',').map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList())).toList())).toList());

/// A published Step item is identified by its immutable item UUID, never by
/// the mutable latest revision of its template code. No authority to publish.
final class PublishedStepOption {
  const PublishedStepOption(this.id,this.templateId,this.templateCode,this.templateRevision,this.templateName,this.sequence,this.name,this.durationDays,this.stageNo,this.verificationRequired);
  final String id,templateId,templateCode,templateName,name;
  final int templateRevision,sequence,durationDays;
  final int? stageNo;
  final bool verificationRequired;
  factory PublishedStepOption.fromJson(PlanJson j){
    final name=planText(j['name'],200);
    if(name!=j['name']||j['verificationRequired'] is! bool)throw const FormatException('Invalid template Step');
    return PublishedStepOption(planId(j['id']),planId(j['templateId']),planText(j['templateCode'],200),planInt(j['templateRevision'],1,2147483647),
      planText(j['templateName'],200),planInt(j['sequence'],1,2147483647),name,planInt(j['durationDays'],0,365),
      j['stageNo']==null?null:planInt(j['stageNo'],1,5),j['verificationRequired'] as bool);
  }
  PlanJson toEditorStep()=>{'name':name,'ownerKind':'manager','durationDays':durationDays.toString(),'costCents':'',
    'stageNo':stageNo,'verificationRequired':verificationRequired,'requiredDocuments':'','templateItemId':id,'preserveTemplatePin':false};
}
final class PublishedStepPage {
  PublishedStepPage(this.offset,this.hasMore,List<PublishedStepOption> items):items=List.unmodifiable(items);
  final int offset;
  final bool hasMore;
  final List<PublishedStepOption> items;
}
PublishedStepPage? decodePublishedStepPage(Object? value){
  if(value==null)return null;
  if(value is! Map||value['publicationAuthority']!=false||value['hasMore'] is! bool||value['items'] is! List)throw const FormatException('Invalid template options');
  final offset=planInt(value['offset'],0,100000),hasMore=value['hasMore'] as bool;
  final rows=value['items'] as List;
  if(rows.length>100||(hasMore&&(rows.length!=100||offset>=100000)))throw const FormatException('Invalid template page');
  final items=rows.map((r)=>PublishedStepOption.fromJson(Map<String,dynamic>.from(r as Map))).toList();
  if(items.map((r)=>r.id.toLowerCase()).toSet().length!=items.length)throw const FormatException('Duplicate template identity');
  return PublishedStepPage(offset,hasMore,items);
}
/// Verify the server did not silently drop or change an explicitly selected
/// template identity. Ordinary legacy unpinned plans retain existing checks.
void requireSavedTemplatePins(PlanJson payload,PlanJson detail){
  final expected=(payload['shipments'] as List).cast<Map>();
  if(!expected.any((s)=>(s['steps'] as List).cast<Map>().any((st)=>st['templateItemId']!=null)))return;
  final actual=(detail['shipments'] as List).cast<Map>();
  if(actual.length!=expected.length)throw StateError('Template pin read-back mismatch');
  for(var i=0;i<expected.length;i++){
    if(actual[i]['shipment_number']!=i+1)throw StateError('Template pin read-back mismatch');
    final wanted=(expected[i]['steps'] as List).cast<Map>(),recorded=(actual[i]['steps'] as List).cast<Map>();
    if(wanted.length!=recorded.length)throw StateError('Template pin read-back mismatch');
    for(var j=0;j<wanted.length;j++){
      final w=wanted[j],a=recorded[j],pin=w['templateItemId'];
      if(a['sequence_no']!=j+1)throw StateError('Template pin read-back mismatch');
      if(pin==null){if(a['template_item_id']!=null)throw StateError('Unexpected template pin');continue;}
      if(a['template_item_id']==null||planId(a['template_item_id']).toLowerCase()!=planId(pin).toLowerCase()||
         a['name']!=w['name']||a['planned_duration_days']!=w['durationDays']||
         a['stage_no']!=w['stageNo']||a['verification_required']!=w['verificationRequired']){
        throw StateError('Template pin read-back mismatch');
      }
    }
  }
}
