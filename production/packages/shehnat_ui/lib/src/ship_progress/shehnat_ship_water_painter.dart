import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Paints the sea behind the ship and the wake across its waterline.
class ShehnatShipWaterPainter extends CustomPainter {
  const ShehnatShipWaterPainter({
    required this.position,
    required this.inset,
    required this.phase,
    required this.rtl,
    required this.indeterminate,
    required this.returning,
    required this.trackColor,
    required this.fillColor,
    required this.waveColor,
    this.foreground = false,
  });

  final double position, inset, phase;
  final bool rtl, indeterminate, returning, foreground;
  final Color trackColor, fillColor, waveColor;

  static double swell(double distance, double phase) =>
      math.sin(2 * math.pi * (distance / 24 + phase));

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - inset * 2;
    if (width <= 0) return;
    final track = Rect.fromLTWH(inset, size.height - 12, width, 8);
    final shipX = inset + width * position;
    canvas.save();
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    if (foreground) {
      _paintWake(canvas, track, shipX, size.width);
    } else {
      final rounded = RRect.fromRectAndRadius(track, const Radius.circular(4));
      canvas.drawRRect(rounded, Paint()..color = trackColor);
      final left = indeterminate
          ? math.max(track.left, shipX - width * .12)
          : track.left;
      final right = indeterminate
          ? math.min(track.right, shipX + width * .12)
          : shipX;
      if (right > left) {
        canvas.clipRRect(rounded);
        canvas.clipRect(Rect.fromLTRB(left, track.top, right, track.bottom));
        canvas.drawRect(track, Paint()..color = fillColor);
        _paintWave(canvas, track, left, right, 1.5, 1.5, phase, .62);
        _paintWave(canvas, track, left, right, 5.2, 1.0, -phase + .3, .26);
      }
    }
    canvas.restore();
  }

  void _paintWave(
    Canvas canvas,
    Rect track,
    double left,
    double right,
    double offset,
    double amplitude,
    double wavePhase,
    double opacity,
  ) {
    double y(double x) =>
        track.top + offset + swell(x - track.left, wavePhase) * amplitude;
    final wave = Path()..moveTo(left, y(left));
    for (var x = left + 2; x < right; x += 2) {
      wave.lineTo(x, y(x));
    }
    wave
      ..lineTo(right, y(right))
      ..lineTo(right, track.bottom)
      ..lineTo(left, track.bottom)
      ..close();
    canvas.drawPath(
      wave,
      Paint()..color = waveColor.withValues(alpha: opacity),
    );
  }

  void _paintWake(Canvas canvas, Rect track, double shipX, double width) {
    // Bend the bright ripple around the hull and taper it out aft.
    final trail = returning ? 1.0 : -1.0;
    final length = inset * 1.65;
    final y = track.top + 2 + swell(shipX - track.left, phase);
    final tail = shipX + trail * length;
    final tip = shipX - trail * inset * .78;
    final bounds = Rect.fromLTRB(
      math.min(tail, tip),
      y - 2,
      math.max(tail, tip),
      y + 4,
    );
    if (bounds.isEmpty) return;
    canvas.clipRect(Rect.fromLTWH(0, 0, width, track.bottom + 2));
    final ripple = Path()
      ..moveTo(tail, y + 2)
      ..quadraticBezierTo(shipX + trail * inset, y + 4, shipX, y + 1)
      ..quadraticBezierTo(shipX - trail * inset * .5, y - 2, tip, y);
    canvas.drawPath(
      ripple,
      Paint()
        ..shader = LinearGradient(
          begin: returning ? Alignment.centerRight : Alignment.centerLeft,
          end: returning ? Alignment.centerLeft : Alignment.centerRight,
          colors: [waveColor.withValues(alpha: 0), waveColor],
        ).createShader(bounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant ShehnatShipWaterPainter oldDelegate) =>
      position != oldDelegate.position ||
      inset != oldDelegate.inset ||
      phase != oldDelegate.phase ||
      rtl != oldDelegate.rtl ||
      indeterminate != oldDelegate.indeterminate ||
      returning != oldDelegate.returning ||
      foreground != oldDelegate.foreground ||
      trackColor != oldDelegate.trackColor ||
      fillColor != oldDelegate.fillColor ||
      waveColor != oldDelegate.waveColor;
}
