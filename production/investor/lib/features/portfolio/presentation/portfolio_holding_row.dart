import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One shipment holding: the investor's money and progress along its stages.
class PortfolioHoldingRow extends StatelessWidget {
  const PortfolioHoldingRow(
    this.holding, {
    super.key,
    this.quantities,
    this.hideAmounts = false,
  });

  final Holding holding;
  final Widget? quantities;
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final h = holding;
    final t = ShehnatTokens.of(context);
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final eta = ListingGroup.fromStatus(h.status) == ListingGroup.ongoing
        ? h.etaDays(DateTime.now())
        : null;
    final amount = Semantics(
      label: '${copy.infoContributed} ${usdFromCents(h.contributedCents)}',
      excludeSemantics: true,
      child: ShehnatFitText(
        usdFromCents(h.contributedCents),
        textDirection: TextDirection.ltr,
        style: text.titleMedium?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final countryStyle = text.bodySmall?.copyWith(
      color: t.inkMuted,
      fontWeight: FontWeight.w600,
    );
    final progressBar = h.stage >= 0 && h.stage <= 6
        ? ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: ShehnatSpace.space1,
              ),
              child: ShehnatShipProgressIndicator(
                basisPoints: h.stage * 10000 ~/ 6,
                showLabel: false,
                shipSize: 44,
                centerShip: true,
                label: '',
                unavailableLabel: '',
              ),
            ),
          )
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        boxShadow: [
          BoxShadow(
            color: t.ink.withValues(alpha: .06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.card),
          side: BorderSide(color: t.signatureLine, width: 0.75),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('holding-${h.id}-${h.versionId}'),
          onTap: () =>
              context.push(holdingLocation(h.id, versionId: h.versionId)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Wraps the status under the name when large text needs it.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ShehnatSpace.space2,
                  children: [
                    Text(h.name, style: text.titleMedium),
                    _ShimmerStatus(
                      label: h.stage == 5
                          ? copy.soldOrWrittenOff
                          : copy.homeStage(h.stage),
                      animate:
                          ListingGroup.fromStatus(h.status) ==
                          ListingGroup.ongoing,
                      style: text.bodyMedium?.copyWith(color: t.inkMuted),
                    ),
                  ],
                ),
                if (progressBar != null)
                  if (h.origin != null && h.destination != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: ShehnatSpace.space1,
                      children: [
                        Text(h.origin!, style: countryStyle),
                        Expanded(child: progressBar),
                        Text(h.destination!, style: countryStyle),
                      ],
                    )
                  else
                    progressBar,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: ShehnatSpace.space2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (!hideAmounts) amount,
                          if (h.status != 'live')
                            Text(copy.listingStatus(h.status)),
                          ?quantities,
                        ],
                      ),
                    ),
                    if (eta != null) ...[
                      const SizedBox(width: ShehnatSpace.space1),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: t.primary.withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            copy.holdingEta(eta),
                            style: text.labelSmall?.copyWith(
                              color: t.primary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (!hideAmounts && h.refundedCents != '0')
                  Text('${copy.refundedLabel} ${usdFromCents(h.refundedCents)}'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShimmerStatus extends StatefulWidget {
  const _ShimmerStatus({
    required this.label,
    required this.animate,
    this.style,
  });

  final String label;
  final bool animate;
  final TextStyle? style;

  @override
  State<_ShimmerStatus> createState() => _ShimmerStatusState();
}

class _ShimmerStatusState extends State<_ShimmerStatus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  void _sync() {
    final enabled =
        widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (enabled) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _ShimmerStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textWidget = Text(widget.label, style: widget.style);
    if (!widget.animate ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return textWidget;
    }
    final t = ShehnatTokens.of(context);
    final base = t.inkMuted;
    final highlight = t.signatureAccent;
    return AnimatedBuilder(
      animation: _controller,
      child: textWidget,
      builder: (context, child) {
        final slide = _controller.value * 3 - 1;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 0.6, 0),
            end: Alignment(slide + 0.6, 0),
            colors: [base, highlight, base],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}
