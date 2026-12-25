import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Paints a shallow animated sea inside a rounded progress track.
/// Its extent is driven exclusively by the indicator's supplied position.
class ShehnatShipWaterPainter extends CustomPainter {
  const ShehnatShipWaterPainter({
    required this.position,
    required this.inset,
    required this.phase,
    required this.rtl,
    required this.indeterminate,
    required this.trackColor,
    required this.fillColor,
    required this.waveColor,
  });

  final double position, inset, phase;
  final bool rtl, indeterminate;
  final Color trackColor, fillColor, waveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final width = math.max(0.0, size.width - inset * 2);
    if (width == 0) return;
    final height = math.min(8.0, size.height / 2);
    final track = Rect.fromLTWH(inset, size.height - 3 - height, width, height);
    final rounded = RRect.fromRectAndRadius(track, Radius.circular(height / 2));
    canvas.save();
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawRRect(rounded, Paint()..color = trackColor);
    canvas.clipRRect(rounded);
    final end = track.left + width * position;
    final left = indeterminate
        ? math.max(track.left, end - width * .12)
        : track.left;
    final right = indeterminate
        ? math.min(track.right, end + width * .12)
        : end;
    if (right > left) {
      final fill = Rect.fromLTRB(left, track.top, right, track.bottom);
      canvas.drawRect(fill, Paint()..color = fillColor);
      canvas.clipRect(fill);
      final wave = Path();
      final length = 16.0;
      for (var x = left; x <= right; x += 1) {
        final y = track.center.dy + math.sin(
          (x - track.left) / length * 2 * math.pi - phase * 2 * math.pi,
        ) * 1.25;
        if (x == left) {
          wave.moveTo(x, y);
        } else {
          wave.lineTo(x, y);
        }
      }
      canvas.drawPath(
        wave,
        Paint()
          ..color = waveColor.withValues(alpha: .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ShehnatShipWaterPainter oldDelegate) =>
      position != oldDelegate.position ||
      inset != oldDelegate.inset ||
      phase != oldDelegate.phase ||
      rtl != oldDelegate.rtl ||
      indeterminate != oldDelegate.indeterminate ||
      trackColor != oldDelegate.trackColor ||
      fillColor != oldDelegate.fillColor ||
      waveColor != oldDelegate.waveColor;
}
