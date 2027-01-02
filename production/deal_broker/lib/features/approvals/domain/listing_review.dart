typedef ReviewJson = Map<String, dynamic>;

String reviewId(Object? v) {
  if(v is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v)) {
    throw const FormatException('Invalid identifier');
  }
  return v;
}
int reviewVersion(Object? v) {
  if(v is! int || v<1) throw const FormatException('Invalid version');
  return v;
}
DateTime reviewDate(Object? v) {
  if(v is! String || !RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(v)) {
    throw const FormatException('Missing timestamp offset');
  }
  return DateTime.parse(v).toUtc();
}
String reviewCents(Object? v) {
  if(v is! String || !RegExp(r'^(0|[1-9][0-9]{0,17})$').hasMatch(v)) {
    throw const FormatException('Invalid minor units');
  }
  return v;
}
String reviewMoney(String v) {
  final n=BigInt.parse(reviewCents(v)), h=BigInt.from(100);
  return '${n~/h}.${(n%h).toString().padLeft(2,'0')}';
}
String reviewPercent(Object? v,int min,int max) {
  if(v is! String||!RegExp(r'^[0-9]{1,3}(\.[0-9]{1,4})?$').hasMatch(v)) {
    throw const FormatException('Invalid percentage');
  }
  final parts=v.split('.');
  final scaled=int.parse(parts[0])*10000+(parts.length==2?int.parse(parts[1].padRight(4,'0')):0);
  if(scaled<min*10000||scaled>max*10000)throw const FormatException('Percentage out of range');
  return v;
}

final class LifecycleEntry {
  LifecycleEntry.fromJson(ReviewJson j): id=reviewId(j['id']),
    previous=j['previous_status'] as String?, next=j['new_status'] as String,
    createdAt=reviewDate(j['created_at']);
  final String id,next;
  final String? previous;
  final DateTime createdAt;
}
final class ListingLifecycle {
  ListingLifecycle.fromJson(ReviewJson j): id=reviewId(j['id']), status=j['status'] as String,
    version=reviewVersion(j['version']), revision=j['revision'] as int,
    deadline=j['depositDeadline']==null?null:reviewDate(j['depositDeadline']),
    walletShort=j['walletShortCents']==null?null:reviewCents(j['walletShortCents']),
    hasMore=j['hasMore'] as bool,
    items=List.unmodifiable((j['items'] as List).map((e)=>LifecycleEntry.fromJson(Map<String,dynamic>.from(e as Map)))) {
    if(revision<0)throw const FormatException('Invalid revision');
  }
  final String id,status;
  final int version,revision;
  final DateTime? deadline;
  /// How much the Wallet lacked when approval returned this listing by itself.
  final String? walletShort;
  final bool hasMore;
  final List<LifecycleEntry> items;
  bool get returned=>status=='returned';
  bool get mayWithdraw=>const {'draft','in_review','returned','awaiting_terms','approved'}.contains(status);
}
final class RevisedOffer {
  RevisedOffer.fromJson(ReviewJson j): id=reviewId(j['id']),
    revision=reviewVersion(j['revision']), listingVersion=reviewVersion(j['listing_version']),
    listingStatus=j['listing_status'] as String,
    capital=reviewPercent(j['manager_capital_pct'],20,90),
    profit=reviewPercent(j['investor_profit_pct'],40,95),
    minimum=reviewCents(j['minimum_investment_cents']),
    reason=j['reason'] as String, expires=reviewDate(j['expires_at']),
    decision=j['decision'] as String?,
    acceptedVersionId=j['accepted_version_id']==null?null:reviewId(j['accepted_version_id']);
  final String id,listingStatus,capital,profit,minimum,reason;
  final String? decision,acceptedVersionId;
  final int revision,listingVersion;
  final DateTime expires;
  bool actionable(ListingLifecycle l,DateTime now)=>l.returned&&listingStatus=='returned'&&
    l.revision==revision&&l.version==listingVersion&&decision==null&&expires.isAfter(now.toUtc());
}
/// Server deposit for the owned approved revision. Not withdrawal eligibility.
final class ApprovedDeposit {
  ApprovedDeposit.fromJson(ReviewSnapshot snapshot,ReviewJson json){
    final l=snapshot.lifecycle,row=snapshot.detail['listing'],plan=snapshot.detail['plan'];
    if(l.status!='approved'||row is! Map||plan is! Map||
        reviewId(plan['id'])!=row['approved_version_id']||plan['revision']!=l.revision||
        json['id']!=l.id||json['status']!=l.status||
        reviewCents(json['target_cents'])!=reviewCents(plan['funding_target_cents'])||
        json['deposit_waived'] is! bool){
      throw StateError('Approved funding unavailable');
    }
    cents=reviewCents(json['manager_deposit_cents']);
    waived=json['deposit_waived'] as bool;
    final amount=BigInt.parse(cents),target=BigInt.parse(reviewCents(json['target_cents']));
    if(target<=BigInt.zero||amount>target||(waived?amount!=BigInt.zero:amount<=BigInt.zero)){
      throw StateError('Invalid deposit disclosure');
    }
  }
  late final String cents;
  late final bool waived;
}
final class ReviewSnapshot {
  ReviewSnapshot(this.lifecycle,List<RevisedOffer> offers,ReviewJson detail,{this.approvedDeposit}):
    offers=List.unmodifiable(offers),detail=Map.unmodifiable(detail) {
    final listing=detail['listing'];
    if(listing is! Map||listing['id']!=lifecycle.id||listing['version']!=lifecycle.version||
        listing['current_revision']!=lifecycle.revision||listing['status']!=lifecycle.status||
        offers.any((o)=>o.listingVersion!=lifecycle.version||o.listingStatus!=lifecycle.status)) {
      throw StateError('Listing changed during refresh');
    }
  }
  final ListingLifecycle lifecycle;
  final List<RevisedOffer> offers;
  final ReviewJson detail;
  final ApprovedDeposit? approvedDeposit;
  bool hasPendingOffer(DateTime now)=>offers.any((o)=>o.actionable(lifecycle,now));
}

int percentUnits(String value){
  final parts=value.split('.');
  return int.parse(parts.first)*10000+(parts.length==2?int.parse(parts[1].padRight(4,'0')):0);
}
/// Indicative arithmetic only; waivers, final deposits and payouts remain server controlled.
BigInt indicativeCapital(String target,String percent){
  final n=BigInt.parse(reviewCents(target))*BigInt.from(percentUnits(reviewPercent(percent,20,90)));
  final divisor=BigInt.from(1000000);
  return (n+divisor-BigInt.one)~/divisor;
}
final class TermsComparison{
  TermsComparison(ReviewSnapshot s,RevisedOffer offer){
    final p=s.detail['plan'];
    if(p is! Map||p['revision']!=offer.revision||offer.revision!=s.lifecycle.revision)throw StateError('Original revision unavailable');
    originalCapital=reviewPercent(p['manager_capital_pct'].toString(),20,90);
    originalProfit=reviewPercent(p['investor_profit_pct'].toString(),40,95);
    originalMinimum=reviewCents(p['minimum_investment_cents']);
    final target=reviewCents(p['funding_target_cents']);
    oldCapitalEstimate=indicativeCapital(target,originalCapital);
    newCapitalEstimate=indicativeCapital(target,offer.capital);
  }
  late final String originalCapital,originalProfit,originalMinimum;
  late final BigInt oldCapitalEstimate,newCapitalEstimate;
}
bool sameLifecycle(ListingLifecycle a,ListingLifecycle b)=>a.id==b.id&&a.version==b.version&&a.revision==b.revision&&a.status==b.status;
List<LifecycleEntry> appendHistory(ListingLifecycle base,List<LifecycleEntry> prior,ListingLifecycle page){
  if(!sameLifecycle(base,page))throw StateError('History changed; refresh');
  final seen=prior.map((e)=>e.id).toSet();
  if(page.items.any((e)=>!seen.add(e.id)))throw StateError('History overlaps; refresh');
  return List.unmodifiable([...prior,...page.items]);
}
