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
    this.centerTrack = false,
    this.hullPivotY = 0,
    this.hullAngle = 0,
  });

  final double position, inset, phase;
  final bool rtl, indeterminate, returning, foreground, centerTrack;
  final Color trackColor, fillColor, waveColor;

  final double hullPivotY, hullAngle;

  // Both layers wrap seamlessly on the 13.6-second controller loop.
  static double _surfaceAngle(double distance, double phase) =>
      2 * math.pi * (distance / 29 + phase * 5);

  static double swell(double distance, double phase) =>
      math.sin(_surfaceAngle(distance, phase));

  static double slope(double distance, double phase) =>
      math.cos(_surfaceAngle(distance, phase));

  static double _undertow(double distance, double phase) =>
      math.sin(2 * math.pi * (distance / 47 - phase * 3) + .8);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - inset * 2;
    if (width <= 0) return;
    final track = Rect.fromLTWH(
      inset,
      centerTrack ? (size.height - 8) / 2 : size.height - 12,
      width,
      8,
    );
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
        _paintWave(
          canvas,
          track,
          left,
          right,
          crest: (x) => 1.9 + 1.55 * swell(x, phase),
          color: Color.lerp(fillColor, waveColor, .72)!,
        );
        _paintWave(
          canvas,
          track,
          left,
          right,
          crest: (x) => 5.5 + 1.1 * _undertow(x, phase),
          color: Color.lerp(fillColor, waveColor, .23)!,
        );
      }
    }
    canvas.restore();
  }

  void _paintWave(
    Canvas canvas,
    Rect track,
    double left,
    double right, {
    required double Function(double) crest,
    required Color color,
  }) {
    double y(double x) => track.top + crest(x - track.left);
    final wave = Path()..moveTo(left, y(left));
    for (var x = left + 2; x < right; x += 2) {
      wave.lineTo(x, y(x));
    }
    wave
      ..lineTo(right, y(right))
      ..lineTo(right, track.bottom)
      ..lineTo(left, track.bottom)
      ..close();
    canvas.drawPath(wave, Paint()..color = color);
  }

  void _paintWake(Canvas canvas, Rect track, double shipX, double width) {
    final tailStrength = indeterminate ? 1.0 : (position * 8).clamp(0.0, 1.0);
    // Match the illustration's rotation pivot and bob, then draw from the
    // stern in hull-local coordinates. Mirroring also mirrors the wake.
    canvas.clipRect(Rect.fromLTWH(0, track.top - 5, width, 14));
    canvas.translate(shipX, hullPivotY);
    canvas.rotate(hullAngle);
    if (returning) canvas.scale(-1, 1);

    final stern = -inset * .58;
    final bow = inset * .78;
    final tail = stern - inset * 1.7 * tailStrength;
    final spread = 1.6 + swell(shipX - track.left, phase) * .55;
    final wake = Path()
      ..moveTo(tail, 2 + spread)
      ..cubicTo(tail * .76, 0, stern - inset * .31, 3, stern, -1)
      ..quadraticBezierTo(0, 2.8, bow, -1.4);
    canvas.drawPath(
      wake,
      Paint()
        ..shader = LinearGradient(
          stops: const [0, .58, 1],
          colors: [
            waveColor.withValues(alpha: 0),
            waveColor.withValues(alpha: .8),
            waveColor.withValues(alpha: .92),
          ],
        ).createShader(Rect.fromLTRB(tail, -3, bow, 4))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.45
        ..strokeCap = StrokeCap.round,
    );

    if (tailStrength == 0) return;
    final foam = Path()
      ..moveTo(tail + inset * .15, 6)
      ..quadraticBezierTo(stern - inset * .56, 6 + spread, stern + 1, 1.5);
    canvas.drawPath(
      foam,
      Paint()
        ..shader = LinearGradient(
          colors: [
            waveColor.withValues(alpha: 0),
            waveColor.withValues(alpha: .52 * tailStrength),
          ],
        ).createShader(Rect.fromLTRB(tail, 1, stern + 1, 8))
        ..style = PaintingStyle.stroke
        ..strokeWidth = .95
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
      centerTrack != oldDelegate.centerTrack ||
      hullPivotY != oldDelegate.hullPivotY ||
      hullAngle != oldDelegate.hullAngle ||
      trackColor != oldDelegate.trackColor ||
      fillColor != oldDelegate.fillColor ||
      waveColor != oldDelegate.waveColor;
}
