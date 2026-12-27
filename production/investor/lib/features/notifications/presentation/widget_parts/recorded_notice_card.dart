part of '../notifications_page.dart';

/// One notice: what it is about first, then what happened and when. Unread
/// ones carry a dot and a heavier title.
class RecordedNoticeCard extends StatelessWidget {
  const RecordedNoticeCard({
    super.key,
    required this.item,
    this.onMarkRead,
    this.onOpen,
  });
  final InboxItem item;
  final VoidCallback? onMarkRead, onOpen;

  IconData get _icon => switch (item.notice.split('.').first) {
    'listing' => Icons.storefront_outlined,
    'shipment' => Icons.directions_boat_outlined,
    'wallet' || 'withdrawal' || 'contribution' =>
      Icons.account_balance_wallet_outlined,
    'expense' || 'overrun' || 'proceeds' => Icons.receipt_long_outlined,
    'kyc' || 'manager' || 'registration' => Icons.verified_user_outlined,
    _ => Icons.notifications_outlined,
  };

  bool get _problem => const [
    'reject',
    'rejected',
    'failed',
    'delay_reported',
    'reversed',
  ].any(item.notice.endsWith);

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: ShehnatTokens.of(context).inkMuted,
    );
    final unread = item.readAt == null;
    final accent = _problem
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(ShehnatSpace.space3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: ShehnatSpace.space3,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: .12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(ShehnatSpace.space2),
                  child: Icon(_icon, size: 22, color: accent),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: ShehnatSpace.space1,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: ShehnatSpace.space2,
                    children: [
                      Expanded(
                        child: Text(
                          item.subject ?? item.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (unread)
                        Semantics(
                          label: copy.unreadLabel,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Icon(Icons.circle, size: 10, color: accent),
                          ),
                        ),
                    ],
                  ),
                  if (item.subject != null)
                    Text(item.label, style: theme.textTheme.bodyMedium),
                  Text(
                    formatInstantText(context, item.deliveredAt),
                    style: muted,
                  ),
                  if (onOpen != null || unread)
                    Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        if (unread)
                          TextButton(
                            onPressed: onMarkRead,
                            child: Text(copy.markAsRead),
                          ),
                        if (onOpen != null)
                          TextButton(
                            onPressed: onOpen,
                            child: Text(copy.openNotice),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
