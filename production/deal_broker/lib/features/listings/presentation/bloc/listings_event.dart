sealed class ListingsEvent {
  const ListingsEvent();
}
final class ListingsRequested extends ListingsEvent {
  const ListingsRequested();
}
final class ListingDraftRequested extends ListingsEvent {
  const ListingDraftRequested();
}

final class ListingRecoveryAcknowledged extends ListingsEvent {const ListingRecoveryAcknowledged();}
