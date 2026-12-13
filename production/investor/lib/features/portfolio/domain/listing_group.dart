/// Listing lifecycle only. Settlement requires its own posted allocation.
enum ListingGroup {
  all,
  active,
  completed,
  cancelled,
  other;

  static ListingGroup fromStatus(String status) => switch (status) {
    'live' => active,
    'completed' => completed,
    'cancelled' => cancelled,
    _ => other,
  };

  bool includes(String status) => this == all || this == fromStatus(status);
}
