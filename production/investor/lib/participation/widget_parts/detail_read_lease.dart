part of '../journey_page.dart';

/// A route owns its detail reads until it leaves the navigation stack.
class DetailReadLease extends StatelessWidget {
  const DetailReadLease({
    super.key,
    required this.listingId,
    required this.child,
  });
  final String listingId;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    return _DetailReadLease(
      key: ValueKey((scope, listingId)),
      scope: scope,
      id: listingId,
      child: child,
    );
  }
}
