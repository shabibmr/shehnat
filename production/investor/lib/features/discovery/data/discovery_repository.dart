import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

final class DiscoveryData {
  DiscoveryData(List<ListingSummary> listings,Map<String,String> categories,Map<String,String> countries):
    listings=List.unmodifiable(listings),categories=Map.unmodifiable(categories),countries=Map.unmodifiable(countries);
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
    return DiscoveryData(ListingSummary.listFromJson(result[0]),names(result[1]),names(result[2]));
  }
}
