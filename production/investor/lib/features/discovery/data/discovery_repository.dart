import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/models/json_read.dart';

final class DiscoveryData {
  DiscoveryData(List<ListingSummary> listings,Map<String,String> categories,Map<String,String> countries,{this.hasMore=false,int? nextOffset}):
    listings=List.unmodifiable(listings),categories=Map.unmodifiable(categories),countries=Map.unmodifiable(countries),nextOffset=nextOffset??listings.length;
  final bool hasMore;
  final int nextOffset;
  final List<ListingSummary> listings;
  final Map<String,String> categories,countries;
}
final class DiscoveryRepository {
  DiscoveryRepository(this.api);
  final InvestorApi api;
  Future<DiscoveryData> load() async {
    final result=await Future.wait([api.listings(),api.categories(),api.countries()]);
    Map<String,String> names(Map<String,dynamic> json)=> {
      for(final item in json['items'] as List)
        if(item is Map && item['id'] is String && item['name'] is String)
          item['id'] as String:item['name'] as String,
    };
    final rows=ListingSummary.listFromJson(result[0]);
    final more=reqBool(result[0],'hasMore');
    _validatePage(rows,more);
    return DiscoveryData(rows,names(result[1]),names(result[2]),hasMore:more);
  }
  Future<DiscoveryData> loadMore(DiscoveryData current) async {
    if(!current.hasMore)return current;
    if(current.nextOffset>100000)throw const FormatException('Discovery page limit exceeded');
    final json=await api.listings(offset:current.nextOffset);
    final rows=ListingSummary.listFromJson(json);
    final more=reqBool(json,'hasMore');
    _validatePage(rows,more);
    final ids=current.listings.map((row)=>row.id).toSet();
    if(rows.any((row)=>ids.contains(row.id))) {
      throw ApiException(409,'discovery_page_changed');
    }
    return DiscoveryData([...current.listings,...rows],current.categories,current.countries,
      hasMore:more,nextOffset:current.nextOffset+rows.length);
  }
  void _validatePage(List<ListingSummary> rows,bool more){
    if((more&&rows.isEmpty)||rows.map((row)=>row.id).toSet().length!=rows.length){
      throw const FormatException('Invalid discovery page');
    }
  }
}
