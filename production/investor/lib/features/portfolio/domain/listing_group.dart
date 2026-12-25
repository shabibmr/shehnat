/// Listing lifecycle only. Settlement requires its own posted allocation.
enum ListingGroup {
  ongoing,
  completed;

  /// A closed Listing is completed, cancelled or withdrawn. Any other state,
  /// including an unfamiliar one, stays on-going and is never read as settled.
  static ListingGroup fromStatus(String status) => switch (status) {
    'completed' || 'cancelled' || 'withdrawn' => completed,
    _ => ongoing,
  };

  /// `cancelled` is kept for links made before the two tabs.
  static ListingGroup fromQuery(String? value) => switch (value) {
    'completed' || 'cancelled' => completed,
    _ => ongoing,
  };

  bool includes(String status) => this == fromStatus(status);
}
