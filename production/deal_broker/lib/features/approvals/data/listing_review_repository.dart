import '../../../core/data/api_client.dart';
import '../domain/listing_review.dart';

typedef ReviewPost=Future<ReviewJson> Function(String path,ReviewJson body);
final class ListingReviewRepository {
  const ListingReviewRepository(this.api,this.post);
  final BrokerApiClient api;
  final ReviewPost post;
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
    return ReviewSnapshot(lifecycle,offers,await api.get(_path(id)));
  }
  Future<ReviewSnapshot> respond(ReviewSnapshot reviewed,RevisedOffer offer,{required bool accept}) async {
    final l=reviewed.lifecycle;
    if(!reviewed.offers.contains(offer)||!offer.actionable(l,DateTime.now()))throw StateError('Offer unavailable');
    final fresh=await load(l.id);
    if(fresh.lifecycle.version!=l.version||!fresh.offers.any((o)=>o.id==offer.id&&
        o.actionable(fresh.lifecycle,DateTime.now())&&o.capital==offer.capital&&o.profit==offer.profit&&
        o.minimum==offer.minimum&&o.reason==offer.reason&&o.expires==offer.expires))throw StateError('Offer changed');
    await post('${_path(l.id)}/terms-response',{'version':l.version,'offerId':offer.id,'decision':accept?'accept':'decline'});
    final confirmed=await load(l.id);
    if(!confirmed.offers.any((o)=>o.id==offer.id&&o.decision==(accept?'accept':'decline'))) {
      throw StateError('Response not confirmed');
    }
    return confirmed;
  }
  Future<ReviewSnapshot> reopen(ReviewSnapshot reviewed) async {
    final l=reviewed.lifecycle;
    if(!l.returned||reviewed.hasPendingOffer(DateTime.now()))throw StateError('Correction unavailable');
    await post('${_path(l.id)}/reopen',{'version':l.version});
    final fresh=await load(l.id);
    if(fresh.lifecycle.status!='draft')throw StateError('Reopen not confirmed');
    return fresh;
  }
  Future<ReviewSnapshot> withdraw(ReviewSnapshot reviewed,String reason) async {
    final l=reviewed.lifecycle;
    final text=reason.trim();
    if(!l.mayWithdraw||text.isEmpty||text.length>1000)throw StateError('Withdrawal unavailable');
    await post('${_path(l.id)}/withdraw',{'version':l.version,'reason':text});
    final fresh=await load(l.id);
    if(fresh.lifecycle.status!='withdrawn')throw StateError('Withdrawal not confirmed');
    return fresh;
  }
}
