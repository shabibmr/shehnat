import '../../domain/listing_review.dart';
final class ReviewState{
 const ReviewState({this.snapshot,this.history=const [],this.hasMore=false,this.busy=false,this.requiresRefresh=false,this.canWrite=false,this.edit=false});
 final ReviewSnapshot? snapshot;
 final List<LifecycleEntry> history;
 final bool hasMore,busy,requiresRefresh,canWrite,edit;
}
