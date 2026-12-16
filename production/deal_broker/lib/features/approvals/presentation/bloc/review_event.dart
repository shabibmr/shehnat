import '../../domain/listing_review.dart';
sealed class ReviewEvent{const ReviewEvent();}
final class ReviewLoad extends ReviewEvent{const ReviewLoad();}
final class ReviewMore extends ReviewEvent{const ReviewMore();}
final class ReviewRespond extends ReviewEvent{const ReviewRespond(this.snapshot,this.offer,this.accept);final ReviewSnapshot snapshot;final RevisedOffer offer;final bool accept;}
final class ReviewReopen extends ReviewEvent{const ReviewReopen(this.snapshot);final ReviewSnapshot snapshot;}
final class ReviewWithdraw extends ReviewEvent{const ReviewWithdraw(this.snapshot,this.reason);final ReviewSnapshot snapshot;final String reason;}
