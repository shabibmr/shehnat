import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Maritime Trade Ledger visual primitives shared across Deal Broker screens,
/// grounded in the HTML mock UI (`mock-deal-broker/assets/styles.css`) and
/// `ShehnatTokens.light`.
abstract final class BrokerLedgerColors {
  static const brand = Color(0xFF06503A);
  static const brandDeep = Color(0xFF043D2C);
  static const brandSoft = Color(0xFFE7F1ED);
  static const sand = Color(0xFFF7F4EC);
  static const subtle = Color(0xFFFBF9F4);
  static const sunken = Color(0xFFEFE9DC);
  static const line = Color(0xFFE3DCCB);
  static const gold = Color(0xFFB39144);
  static const goldOnBrand = Color(0xFFDEC792);
  static const goldSoft = Color(0xFFF5EFE0);
  static const gain = Color(0xFF2F7D1F);
  static const gainBg = Color(0xFFEDF6EA);
  static const loss = Color(0xFFB42318);
  static const lossBg = Color(0xFFFDF0EF);
  static const warning = Color(0xFF93370D);
  static const warningBg = Color(0xFFFDF3EB);
  static const info = Color(0xFF1F5E8C);
  static const infoBg = Color(0xFFECF4FA);

  static const doorPalette = <Color>[
    Color(0xFF06503A),
    Color(0xFF1D567E),
    Color(0xFF87471E),
    Color(0xFF54416B),
    Color(0xFF28665C),
    Color(0xFF7A5E22),
  ];

  static Color doorColorFor(int index) =>
      doorPalette[index.abs() % doorPalette.length];
}

class BrokerHeroCard extends StatelessWidget {
  const BrokerHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrokerLedgerColors.brand, BrokerLedgerColors.brandDeep],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
  }
}

class BrokerKpiItem {
  const BrokerKpiItem({
    required this.label,
    required this.value,
    this.subtitle,
    this.valueColor,
  });
  final String label;
  final String value;
  final String? subtitle;
  final Color? valueColor;
}

class BrokerKpiStrip extends StatelessWidget {
  const BrokerKpiStrip({super.key, required this.items});
  final List<BrokerKpiItem> items;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 720
            ? items.length.clamp(1, 4)
            : constraints.maxWidth >= 420
                ? 2
                : 1;
        final width = (constraints.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: t.surface,
                    border: Border.all(color: BrokerLedgerColors.line),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: t.inkMuted,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.value,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              color: item.valueColor ?? t.ink,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                      if (item.subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.subtitle!,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: t.inkMuted,
                                fontWeight: FontWeight.w400,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class BrokerStatusPill extends StatelessWidget {
  const BrokerStatusPill({super.key, required this.status, this.label});
  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, defaultText) = switch (status) {
      'draft' => (BrokerLedgerColors.sunken, ShehnatTokens.of(context).ink, 'Draft'),
      'in_review' || 'pending_review' || 'submitted' || 'under_review' => (
        BrokerLedgerColors.infoBg,
        BrokerLedgerColors.info,
        status.replaceAll('_', ' '),
      ),
      'approved' || 'active' || 'live' => (
        BrokerLedgerColors.brandSoft,
        BrokerLedgerColors.brand,
        status.replaceAll('_', ' '),
      ),
      'completed' || 'settled' => (
        BrokerLedgerColors.gainBg,
        BrokerLedgerColors.gain,
        status.replaceAll('_', ' '),
      ),
      'returned' || 'onboarding' || 'awaiting_terms' => (
        BrokerLedgerColors.warningBg,
        BrokerLedgerColors.warning,
        status.replaceAll('_', ' '),
      ),
      'rejected' || 'cancelled' || 'suspended' || 'revoked' => (
        BrokerLedgerColors.lossBg,
        BrokerLedgerColors.loss,
        status.replaceAll('_', ' '),
      ),
      _ => (
        BrokerLedgerColors.sunken,
        ShehnatTokens.of(context).ink,
        status.replaceAll('_', ' '),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label ?? defaultText,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
      ),
    );
  }
}

class BrokerKvRow extends StatelessWidget {
  const BrokerKvRow({
    super.key,
    required this.label,
    required this.value,
    this.showDivider = true,
  });
  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: BrokerLedgerColors.line),
              ),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: t.inkMuted,
                  ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: t.ink,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class BrokerContainerDoorCard extends StatelessWidget {
  const BrokerContainerDoorCard({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.body,
    this.doorIndex = 0,
    this.onTap,
  });
  final String eyebrow;
  final String title;
  final Widget body;
  final int doorIndex;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final door = BrokerLedgerColors.doorColorFor(doorIndex);
    final card = Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: BrokerLedgerColors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            color: door,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 3,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 3,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: body,
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: card,
    );
  }
}

class BrokerSectionHeader extends StatelessWidget {
  const BrokerSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: t.inkMuted,
                      ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
