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
  }) : indeterminate = false,
       assert(shipSize > 0 && shipSize < double.infinity);

  const ShehnatShipProgressIndicator.indeterminate({
    super.key,
    required this.label,
    this.showLabel = true,
    this.animate = true,
    this.shipSize = 40,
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

  @override
  State<ShehnatShipProgressIndicator> createState() =>
      _ShehnatShipProgressIndicatorState();
}

class _ShehnatShipProgressIndicatorState
    extends State<ShehnatShipProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _water = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  bool get _valid => widget.basisPoints != null &&
      widget.basisPoints! >= 0 &&
      widget.basisPoints! <= 10000;

  void _syncMotion() {
    final enabled = widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context) &&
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
    final still = !widget.animate || MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context) || points == 10000;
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
          if (widget.showLabel || still)
            Wrap(
              spacing: ShehnatSpace.space1,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(widget.label),
                if (percent != null)
                  Text(
                    percent,
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
                return SizedBox(
                  width: width,
                  height: shipSize + 8,
                  child: AnimatedBuilder(
                    animation: _water,
                    child: ShehnatIllustration(
                      ShehnatArt.shipment,
                      size: shipSize,
                    ),
                    builder: (context, art) {
                      final phase = still ? 0.0 : _water.value;
                      // For unknown duration, a short non-cumulative segment
                      // travels back and forth; it is never a percent fill.
                      final drift = .2 + .6 *
                          (1 - math.cos(2 * math.pi * phase)) / 2;
                      final logicalPosition = widget.indeterminate
                          ? (still ? .5 : drift)
                          : points! / 10000;
                      final start = shipSize / 2;
                      final span = math.max(0.0, width - shipSize);
                      final x = start + span *
                          (rtl ? 1 - logicalPosition : logicalPosition);
                      final wave = still ? 0.0 : math.sin(phase * 2 * math.pi);
                      final bob = wave * math.min(1.5, shipSize * .035);
                      final rotation = still ? 0.0 :
                          math.cos(phase * 2 * math.pi) * math.pi / 90;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: ShehnatShipWaterPainter(
                                position: logicalPosition,
                                inset: start,
                                phase: phase,
                                rtl: rtl,
                                indeterminate: widget.indeterminate,
                                trackColor: tokens.surfaceSubtle,
                                fillColor: tokens.primary,
                                waveColor: tokens.onPrimary,
                              ),
                            ),
                          ),
                          Positioned(
                            left: x - shipSize / 2,
                            bottom: 2 + bob,
                            child: Transform.rotate(
                              angle: rotation,
                              child: Transform.flip(
                                // Existing Dimensions artwork has its bow at
                                // logical left. Face the direction of travel.
                                flipX: widget.indeterminate && !still
                                    ? rtl == (phase < .5)
                                    : !rtl,
                                child: art,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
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
