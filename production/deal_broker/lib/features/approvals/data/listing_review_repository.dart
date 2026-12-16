import '../../../core/data/api_client.dart';
import '../domain/listing_review.dart';

typedef ReviewPost=Future<ReviewJson> Function(String path,ReviewJson body);
final class ListingReviewRepository {
  const ListingReviewRepository(this.api,this.post,{this.allowWrites=true,this.allowTerms=true,this.allowWithdraw=true});
  final bool allowWrites,allowTerms,allowWithdraw;
  final BrokerApiClient api;
  final ReviewPost post;
  bool get isCurrent=>api.session.isCurrent;
  Future<void> requireWriter()async{
    if(!allowWrites)throw StateError('Batch 2 writes unavailable');
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['accountType']!='customer'||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||
      m['role']!='active'||m['profile'] is! Map||a['permissions'] is! List||!(a['permissions'] as List).contains('listing.create')) {throw StateError('Manager permission required');}
  }
  String _path(String id)=>'/api/v1/me/listings/${reviewId(id)}';

  Future<ListingLifecycle> history(String id,{int offset=0}) async {
    if(offset<0||offset>100000)throw ArgumentError('Invalid offset');
    final l=ListingLifecycle.fromJson(await api.get('${_path(id)}/lifecycle?offset=$offset'));
    if(l.id!=id)throw StateError('Unexpected listing');
    return l;
  }
  Future<ReviewSnapshot> load(String id) async {
    final lifecycle=await history(id);
    final result=await api.get('${_path(id)}/terms-offers');
    final offers=(result['items'] as List).map((e)=>RevisedOffer.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    final snapshot=ReviewSnapshot(lifecycle,offers,await api.get(_path(id)));
    if(!isCurrent)throw StateError('Session changed');
    if(lifecycle.status!='approved')return snapshot;
    ApprovedDeposit? deposit;
    try{
      final result=await api.get('/api/v1/listings/${reviewId(id)}/funding');
      deposit=ApprovedDeposit.fromJson(snapshot,result);
    }catch(_){
      // Missing or invalid disclosure is unavailable, never zero.
    }
    if(!isCurrent)throw StateError('Session changed');
    final current=await history(id);
    if(!isCurrent||!sameLifecycle(lifecycle,current)){
      throw StateError('Approved listing changed; refresh');
    }
    return ReviewSnapshot(lifecycle,offers,snapshot.detail,approvedDeposit:deposit);
  }
  Future<ReviewSnapshot> respond(ReviewSnapshot reviewed,RevisedOffer offer,{required bool accept}) async {
    if(!allowTerms)throw StateError('Terms response unavailable');
    await requireWriter();
    final l=reviewed.lifecycle;
    if(!reviewed.offers.contains(offer)||!offer.actionable(l,DateTime.now()))throw StateError('Offer unavailable');
    final fresh=await load(l.id);
    if(fresh.lifecycle.version!=l.version||!fresh.offers.any((o)=>o.id==offer.id&&
        o.actionable(fresh.lifecycle,DateTime.now())&&o.capital==offer.capital&&o.profit==offer.profit&&
        o.minimum==offer.minimum&&o.reason==offer.reason&&o.expires==offer.expires)) {throw StateError('Offer changed');}
    TermsComparison(reviewed,offer);
    TermsComparison(fresh,fresh.offers.singleWhere((o)=>o.id==offer.id));
    final confirmed=await _command(l.id,'terms-response',{'version':l.version,'offerId':offer.id,'decision':accept?'accept':'decline'},
      (s)=>s.lifecycle.revision==l.revision+(accept?1:0)&&s.lifecycle.status==(accept?'in_review':'returned')&&
        s.offers.any((o)=>o.id==offer.id&&o.decision==(accept?'accept':'decline')));

    if(!confirmed.offers.any((o)=>o.id==offer.id&&o.decision==(accept?'accept':'decline'))) {
      throw StateError('Response not confirmed');
    }
    return confirmed;
  }
  Future<ReviewSnapshot> reopen(ReviewSnapshot reviewed) async {
    await requireWriter();
    final l=reviewed.lifecycle;
    if(!l.returned||reviewed.hasPendingOffer(DateTime.now()))throw StateError('Correction unavailable');
    final current=await load(l.id);
    if(!sameLifecycle(l,current.lifecycle)||current.hasPendingOffer(DateTime.now()))throw StateError('Listing changed');
    final fresh=await _command(l.id,'reopen',{'version':l.version},(s)=>s.lifecycle.status=='draft'&&s.lifecycle.revision==l.revision&&s.lifecycle.version==l.version+1);
    if(fresh.lifecycle.status!='draft')throw StateError('Reopen not confirmed');
    return fresh;
  }
  Future<ReviewSnapshot> withdraw(ReviewSnapshot reviewed,String reason) async {
    if(!allowWithdraw)throw StateError('Withdrawal unavailable');
    await requireWriter();
    final l=reviewed.lifecycle;
    final text=reason.trim();
    if(!l.mayWithdraw||text.isEmpty||text.length>1000)throw StateError('Withdrawal unavailable');
    final current=await load(l.id);
    if(!sameLifecycle(l,current.lifecycle))throw StateError('Listing changed');
    final fresh=await _command(l.id,'withdraw',{'version':l.version,'reason':text},(s)=>s.lifecycle.status=='withdrawn'&&s.lifecycle.version==l.version+1);
    if(fresh.lifecycle.status!='withdrawn')throw StateError('Withdrawal not confirmed');
    return fresh;
  }
  Future<ReviewSnapshot> _command(String id,String action,ReviewJson body,bool Function(ReviewSnapshot) confirmed)async{
    // An uncertain response is not a receipt. Require explicit refresh;
    // a matching state could have been produced by another session.
    final receipt=await post('${_path(id)}/$action',body);
    final accepting=action=='terms-response'&&body['decision']=='accept';
    // Migration 042 reopens, creates a revision and submits (three increments).
    final expected=(body['version'] as int)+(accepting?3:1);
    if(!isCurrent||receipt['version']!=expected)throw StateError('Command receipt not confirmed');
    if(action=='reopen'||action=='withdraw'){
      if(receipt['id']!=id||receipt['status']!=(action=='reopen'?'draft':'withdrawn')){
        throw StateError('Command receipt not confirmed');
      }
    }else if(action=='terms-response'){
      final accept=body['decision']=='accept';
      if(receipt['status']!=(accept?'in_review':'returned')){
        throw StateError('Terms receipt not confirmed');
      }
      if(accept){reviewId(receipt['listingVersionId']);reviewId(receipt['approvalRequestId']);}
    }else{
      throw StateError('Unsupported review command');
    }
    final current=await load(id);
    if(current.lifecycle.version!=expected)throw StateError('Listing changed; refresh');
    if(accepting){
      final plan=current.detail['plan'];
      if(plan is! Map||plan['id']!=receipt['listingVersionId']||current.lifecycle.status!='in_review'||
          !current.offers.any((o)=>o.id==body['offerId']&&o.decision=='accept'&&o.acceptedVersionId==receipt['listingVersionId'])){
        throw StateError('Accepted revision not confirmed');
      }
    }
    if(!confirmed(current))throw StateError('Command outcome not confirmed');
    return current;
  }
}
