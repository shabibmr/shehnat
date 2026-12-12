import 'package:shehnat_investor/models/records.dart';
import '../../data/discovery_repository.dart';

final class DiscoveryState {
  const DiscoveryState({this.data,this.loading=true,this.failed=false,this.loadingMore=false,this.pageFailed=false,this.query='',this.category,this.origin,this.destination});
  final DiscoveryData? data;
  final bool loading,failed,loadingMore,pageFailed;
  final String query;
  final String? category,origin,destination;
  List<ListingSummary> get visible {
    final snapshot=data;
    if(snapshot==null)return const [];
    final q=query.trim().toLowerCase();
    return snapshot.listings.where((l)=>
      (category==null||l.categoryId==category)&&
      (origin==null||l.originCountryId==origin)&&
      (destination==null||l.destinationCountryId==destination)&&
      [l.name,snapshot.categories[l.categoryId]??'',snapshot.countries[l.originCountryId]??'',snapshot.countries[l.destinationCountryId]??'']
        .any((s)=>s.toLowerCase().contains(q))).toList(growable:false);
  }
}
