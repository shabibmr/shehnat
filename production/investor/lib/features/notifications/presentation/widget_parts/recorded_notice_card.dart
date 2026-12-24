part of '../notifications_page.dart';

class RecordedNoticeCard extends StatelessWidget {
  const RecordedNoticeCard({
    super.key,
    required this.item,
    this.onMarkRead,
    this.onOpen,
  });
  final InboxItem item;
  final VoidCallback? onMarkRead, onOpen;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return InvestorCompactPanel(
      title: item.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatMetricGroup(
            minimumCellWidth: 136,
            maxColumns: 2,
            items: [
              ShehnatDisplayValue(
                copy.infoNoticeState,
                item.readAt == null ? copy.unreadLabel : copy.read,
              ),
              ShehnatDisplayValue(
                copy.infoNoticeDeliveredAt,
                formatInstantText(context, item.deliveredAt),
              ),
              if (item.readAt case final readAt?)
                ShehnatDisplayValue(
                  copy.infoNoticeReadAt,
                  formatInstantText(context, readAt),
                ),
            ],
          ),
          if (onOpen != null)
            TextButton(onPressed: onOpen, child: Text(copy.openNotice)),
          if (item.readAt == null)
            TextButton(onPressed: onMarkRead, child: Text(copy.markAsRead)),
        ],
      ),
    );
  }
}
