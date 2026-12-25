import 'package:material_ui/material_ui.dart';

/// Decorative maritime treatment for the authenticated Home opportunity card.
/// The commodity illustration, title and action are independent widgets; no
/// amount, listing name, status or text is baked into the painted hull.
class HomeMaritimeHero extends StatelessWidget {
  const HomeMaritimeHero({
    super.key,
    required this.artwork,
    required this.title,
    required this.semanticTitle,
    required this.actionLabel,
  });

  final Widget artwork;
  final String title, semanticTitle, actionLabel;
  static const _artHeight = 146.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return CustomPaint(
      key: const Key('home-maritime-hero'),
      painter: const _MaritimeHullPainter(_artHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _artHeight,
            child: Align(
              alignment: const Alignment(-.56, .9),
              child: artwork,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(23, 6, 23, 36),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    semanticsLabel: semanticTitle,
                    style: text.titleLarge?.copyWith(
                      color: const Color(0xFFFFF4D9),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF3D27F), Color(0xFFC69A42)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    child: Text(
                      actionLabel,
                      style: text.labelLarge?.copyWith(
                        color: const Color(0xFF092E24),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Vector vessel with a raised bow, cream bridge, brass trim and layered sea.
/// Paint scales horizontally while the hull grows to accommodate long titles
/// and accessibility text. Never represents the recorded vessel or its status.
class _MaritimeHullPainter extends CustomPainter {
  const _MaritimeHullPainter(this.deck);

  final double deck;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF9ED), Color(0xFFE8DCC7)],
      ).createShader(area),
    );
    canvas.save();
    canvas.scale(size.width / 340, 1);
    final end = size.height;
    final bottom = end - 25;
    final gold = Paint()
      ..color = const Color(0xFFB68B37)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    // Bridge and wheelhouse sit above the bow.
    final cabin = Path()
      ..moveTo(209, deck - 12)
      ..lineTo(209, deck - 56)
      ..lineTo(224, deck - 56)
      ..lineTo(224, deck - 80)
      ..quadraticBezierTo(264, deck - 91, 292, deck - 76)
      ..lineTo(292, deck - 49)
      ..lineTo(303, deck - 49)
      ..lineTo(303, deck - 22)
      ..close();
    canvas.drawPath(
      cabin,
      Paint()..shader = LinearGradient(
        colors: const [Color(0xFFFFF6D9), Color(0xFFBEA679)],
      ).createShader(Rect.fromLTRB(209, deck - 90, 303, deck)),
    );
    for (var i = 0; i < 5; i++) {
      final x = 228.0 + i * 12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, deck - 74, 9, 11),
          const Radius.circular(1.5),
        ),
        Paint()..color = const Color(0xFF164A40),
      );
    }
    canvas.drawLine(Offset(250, deck - 88), Offset(250, deck - 126), gold);
    canvas.drawLine(Offset(241, deck - 118), Offset(259, deck - 118), gold);
    final flag = Path()
      ..moveTo(251, deck - 116)
      ..quadraticBezierTo(266, deck - 123, 282, deck - 113)
      ..lineTo(282, deck - 95)
      ..quadraticBezierTo(268, deck - 105, 251, deck - 98)
      ..close();
    canvas.drawPath(flag, Paint()..color = const Color(0xFF07513E));
    canvas.drawCircle(Offset(250, deck - 128), 2.5,
        Paint()..color = const Color(0xFFDBB65C));

    final hull = Path()
      ..moveTo(10, deck - 4)
      ..cubicTo(99, deck + 5, 192, deck - 7, 235, deck - 22)
      ..quadraticBezierTo(292, deck - 45, 331, deck - 43)
      ..quadraticBezierTo(313, deck - 23, 308, bottom - 1)
      ..quadraticBezierTo(197, bottom + 10, 35, bottom - 2)
      ..quadraticBezierTo(15, bottom - 10, 10, deck - 4)
      ..close();
    canvas.drawPath(
      hull,
      Paint()..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [Color(0xFF12664E), Color(0xFF032D24)],
      ).createShader(Rect.fromLTRB(0, deck - 43, 340, bottom)),
    );
    final trim = Path()
      ..moveTo(10, deck - 4)
      ..cubicTo(99, deck + 5, 192, deck - 7, 235, deck - 22)
      ..quadraticBezierTo(292, deck - 45, 331, deck - 43);
    canvas.drawPath(trim, gold..strokeWidth = 3.2);
    // Gold rail uprights above the raised bow.
    for (var i = 0; i < 8; i++) {
      final x = 239.0 + i * 12;
      final y = deck - 22 - i * 2.9;
      canvas.drawLine(Offset(x, y), Offset(x, y - 8), gold..strokeWidth = 1);
    }
    canvas.drawLine(Offset(239, deck - 30), Offset(323, deck - 50), gold);
    final waterline = Path()
      ..moveTo(29, bottom - 6)
      ..quadraticBezierTo(163, bottom + 3, 309, bottom - 6);
    canvas.drawPath(waterline, gold..strokeWidth = 1.8);
    // Layered waves overlap only the decorative lower edge of the hull.
    const colors = [Color(0xFF578D7E), Color(0xFF216D5B), Color(0xFF0A4A3E)];
    for (var i = 0; i < colors.length; i++) {
      final y = bottom - 3 + i * 8;
      final wave = Path()
        ..moveTo(0, y)
        ..cubicTo(42, y - 13, 84, y + 12, 132, y)
        ..cubicTo(177, y - 10, 215, y + 12, 260, y - 2)
        ..quadraticBezierTo(310, y - 10, 340, y)
        ..lineTo(340, end)
        ..lineTo(0, end)
        ..close();
      canvas.drawPath(wave, Paint()..color = colors[i]);
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(42, y - 13, 84, y + 12, 132, y)
          ..cubicTo(177, y - 10, 215, y + 12, 260, y - 2)
          ..quadraticBezierTo(310, y - 10, 340, y),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFFEBF4DE).withValues(alpha: .65)
          ..strokeWidth = 1.2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MaritimeHullPainter oldDelegate) =>
      oldDelegate.deck != deck;
}
