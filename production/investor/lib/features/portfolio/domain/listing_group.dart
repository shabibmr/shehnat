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

  static ListingGroup fromQuery(String? value) => switch (value) {
    'active' => active,
    'completed' => completed,
    'cancelled' => cancelled,
    'other' => other,
    _ => all,
  };

  bool includes(String status) => this == all || this == fromStatus(status);
}
