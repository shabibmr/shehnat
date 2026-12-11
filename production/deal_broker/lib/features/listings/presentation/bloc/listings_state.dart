import '../../domain/listings.dart';

sealed class ListingsState {
  const ListingsState();
}
final class ListingsLoading extends ListingsState {
  const ListingsLoading();
}
final class ListingsReady extends ListingsState {
  const ListingsReady(this.snapshot, {this.created});
  final ListingsSnapshot snapshot;
  final OwnedListing? created;
}
final class ListingsCreating extends ListingsState {
  const ListingsCreating();
}
final class ListingsFailure extends ListingsState {
  const ListingsFailure({this.uncertainCreate = false});
  final bool uncertainCreate;
}
