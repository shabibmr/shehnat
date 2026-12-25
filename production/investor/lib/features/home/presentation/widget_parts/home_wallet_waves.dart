part of '../home_overview.dart';

/// Decorative linework only. No financial meaning or animation timer.
class _HomeWalletWaves extends CustomPainter {
  const _HomeWalletWaves();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF07523F), Color(0xFF042B24)],
      ).createShader(rect),
    );
    for (var i = 0; i < 9; i++) {
      final y = size.height * .71 + i * 2.4;
      final wave = Path()
        ..moveTo(0, y)
        ..cubicTo(size.width * .23, y - 34, size.width * .36, y + 24,
            size.width * .54, y - 8)
        ..cubicTo(size.width * .74, y - 48, size.width * .84, y + 4,
            size.width, y - 24);
      canvas.drawPath(
        wave,
        Paint()
          ..color = i == 0
              ? const Color(0xFFD9B65E)
              : const Color(0xFF297B68).withValues(alpha: .28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 0 ? 1.2 : .8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HomeWalletWaves oldDelegate) => false;
}
