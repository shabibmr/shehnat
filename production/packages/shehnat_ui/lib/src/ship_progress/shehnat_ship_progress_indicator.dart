import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../illustrations.dart';
import '../tokens.dart';
import 'shehnat_ship_water_painter.dart';

/// A decorative ship pulling an authoritative progress track.
///
/// In determinate mode [basisPoints] is supplied by the caller (4100 = 41%).
/// Null and out-of-range values show [unavailableLabel], never zero or a
/// loading animation. Indeterminate mode has no cumulative fill or percentage.
/// Labels must be localized by the host application.
class ShehnatShipProgressIndicator extends StatefulWidget {
  const ShehnatShipProgressIndicator({
    super.key,
    required this.basisPoints,
    required this.label,
    required this.unavailableLabel,
    this.showLabel = true,
    this.animate = true,
    this.shipSize = 40,
    this.art = ShehnatArt.shipment,
    this.marker,
    this.centerShip = false,
  }) : indeterminate = false,
       assert(shipSize > 0 && shipSize < double.infinity);

  const ShehnatShipProgressIndicator.indeterminate({
    super.key,
    required this.label,
    this.showLabel = true,
    this.animate = true,
    this.shipSize = 40,
    this.art = ShehnatArt.shipment,
    this.marker,
    this.centerShip = false,
  }) : indeterminate = true,
       basisPoints = null,
       unavailableLabel = '',
       assert(shipSize > 0 && shipSize < double.infinity);

  final int? basisPoints;
  final String label;
  final String unavailableLabel;
  final bool indeterminate;
  final bool showLabel;
  final bool animate;
  final double shipSize;
  final ShehnatArt art;

  /// Optional custom marker widget replacing the vector [art] badge.
  final Widget? marker;

  /// Vertically centers both the ship and progress track within the indicator.
  final bool centerShip;

  @override
  State<ShehnatShipProgressIndicator> createState() =>
      _ShehnatShipProgressIndicatorState();
}

class _ShehnatShipProgressIndicatorState
    extends State<ShehnatShipProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _water = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 13600),
  );

  bool get _valid =>
      widget.basisPoints != null &&
      widget.basisPoints! >= 0 &&
      widget.basisPoints! <= 10000;

  void _syncMotion() {
    final enabled =
        widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        (widget.indeterminate || (_valid && widget.basisPoints! < 10000));
    if (enabled) {
      if (!_water.isAnimating) _water.repeat();
    } else {
      _water.stop();
      _water.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant ShehnatShipProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  @override
  void dispose() {
    _water.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ShehnatTokens.of(context);
    if (!widget.indeterminate && !_valid) {
      return Semantics(
        label: '${widget.label}: ${widget.unavailableLabel}',
        excludeSemantics: true,
        child: Text('${widget.label}: ${widget.unavailableLabel}'),
      );
    }
    final points = widget.basisPoints;
    final percent = points == null
        ? null
        : points % 100 == 0
        ? '${points ~/ 100}%'
        : '${points ~/ 100}.${(points % 100).toString().padLeft(2, '0')}%';
    final motionDisabled =
        !widget.animate ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    final still = motionDisabled || points == 10000;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: widget.label,
      value: percent,
      liveRegion: widget.indeterminate,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showLabel)
            Wrap(
              spacing: ShehnatSpace.space1,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  widget.label,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (percent != null)
                  Text(
                    percent,
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          RepaintBoundary(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : 240.0;
                final shipSize = math.min(widget.shipSize, width);
                final isShip =
                    widget.marker == null && widget.art == ShehnatArt.shipment;
                final centerTrack = !isShip || widget.centerShip;
                final containerHeight = isShip && !widget.centerShip
                    ? shipSize + 12
                    : shipSize + 4;
                return SizedBox(
                  width: width,
                  height: containerHeight,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(motionDisabled),
                    tween: Tween(end: (points ?? 5000) / 10000),
                    duration: motionDisabled
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    child: widget.marker != null
                        ? SizedBox.square(
                            dimension: shipSize,
                            child: Center(child: widget.marker),
                          )
                        : isShip
                        ? ShehnatIllustration(widget.art, size: shipSize)
                        : SizedBox.square(
                            dimension: shipSize,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: tokens.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF0B5844),
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: ShehnatIllustration(
                                  widget.art,
                                  size: math.max(12.0, shipSize - 10),
                                ),
                              ),
                            ),
                          ),
                    builder: (context, progress, art) => AnimatedBuilder(
                      animation: _water,
                      child: art,
                      builder: (context, art) {
                        final phase = still ? 0.0 : _water.value;
                        final voyage = (phase * 4) % 1;
                        final cycle = 2 * math.pi * voyage;
                        final drift = .2 + .6 * (1 - math.cos(cycle)) / 2;
                        final position = widget.indeterminate
                            ? (still ? .5 : drift)
                            : progress;
                        final inset = shipSize / 2;
                        final distance = (width - shipSize) * position;
                        final x = rtl
                            ? width - inset - distance
                            : inset + distance;
                        final wave = ShehnatShipWaterPainter.swell(
                          distance,
                          phase,
                        );
                        final bob = still || !isShip
                            ? 0.0
                            : wave * math.min(2.0, shipSize * .06);
                        final angle = still || !isShip
                            ? 0.0
                            : ShehnatShipWaterPainter.slope(distance, phase) *
                                  math.pi /
                                  72;
                        final returning = widget.indeterminate && voyage >= .5;
                        final shipBottom = isShip && !widget.centerShip
                            ? 8 - shipSize * .14 - bob
                            : (containerHeight - shipSize) / 2 +
                                  (isShip ? 8 - bob : 0);
                        const hullAlignment = Alignment(0, .72);
                        final hullPivotY =
                            containerHeight -
                            shipBottom -
                            shipSize * (1 - hullAlignment.y) / 2;
                        final waveColor =
                            Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFFA9E5CE)
                            : const Color(0xFF77C3AF);
                        ShehnatShipWaterPainter water({
                          bool foreground = false,
                        }) => ShehnatShipWaterPainter(
                          position: position,
                          inset: inset,
                          phase: phase,
                          rtl: rtl,
                          indeterminate: widget.indeterminate,
                          returning: returning,
                          trackColor: tokens.surfaceSubtle,
                          fillColor: const Color(0xFF0B5844),
                          waveColor: waveColor,
                          foreground: foreground,
                          centerTrack: centerTrack,
                          hullAngle: foreground ? angle : 0,
                          hullPivotY: foreground ? hullPivotY : 0,
                        );
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(painter: water()),
                            ),
                            Positioned(
                              left: x - inset,
                              // The artwork's hull ends near 86% of its square.
                              bottom: shipBottom,
                              child: isShip
                                  ? Transform.rotate(
                                      alignment: hullAlignment,
                                      angle: rtl ? -angle : angle,
                                      child: Transform.flip(
                                        flipX: rtl == returning,
                                        child: art,
                                      ),
                                    )
                                  : art!,
                            ),
                            if (isShip)
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: water(foreground: true),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
