import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';

/// Validated delivery/read markers only. The caller owns acknowledgement;
/// tapping never optimistically changes the recorded read state.
class InboxDeliveryCard extends StatelessWidget {
  const InboxDeliveryCard({super.key, required this.item, this.onMarkRead});
  final InboxItem item;
  final ValueChanged<String>? onMarkRead;

  InvestorDimension get artwork {
    final notice = item.notice;
    if (notice.startsWith('kyc.') || notice.startsWith('registration.')) {
      return notice == 'kyc.returned' || notice == 'kyc.rejected'
          ? InvestorDimension.correction : InvestorDimension.security;
    }
    if (notice.startsWith('shipment.') || notice.startsWith('listing.')) {
      return InvestorDimension.warehouse;
    }
    if (notice.startsWith('wallet.') || notice.startsWith('withdrawal.') ||
        notice.startsWith('contribution.')) {
      return InvestorDimension.statement;
    }
    return InvestorDimension.guide;
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final unread = item.readAt == null;
    return ShehnatPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InvestorDimensionArt(artwork, size: 44),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(item.label,
                    style: Theme.of(context).textTheme.titleMedium)),
                  Text(unread ? copy.unreadLabel : copy.read),
                ],
              )),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(copy.delivered(item.deliveredAt)),
          if (unread)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: onMarkRead == null ? null : () => onMarkRead!(item.id),
                child: Text(copy.markAsRead),
              ),
            ),
        ],
      ),
    );
  }
}
