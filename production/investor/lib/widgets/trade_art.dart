import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

/// The transparent vector ship overlaps the upper edge; its allocated top
/// space avoids clipping or covering adjacent content in a scrolling page.
class DemoInvitationCard extends StatelessWidget {
  const DemoInvitationCard({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 54),
              padding: const EdgeInsets.fromLTRB(16, 58, 16, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFF155A49), Color(0xFF06392F)],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    copy.demoInvitationTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    copy.demoInvitationBody,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: const Color(0xFFCADDD1)),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    key: const Key('try-demo'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE5D0A6),
                      foregroundColor: const Color(0xFF073F35),
                    ),
                    onPressed: onPressed,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(copy.tryTheDemo),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward, size: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: 230,
                    height: 112,
                    child: CustomPaint(painter: _TradeShipPainter()),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _polygon(Canvas canvas, Paint paint, int color, List<Offset> points) {
  paint.color = Color(color);
  final path = Path()..addPolygon(points, true);
  canvas.drawPath(path, paint);
}

class _TradeShipPainter extends CustomPainter {
  const _TradeShipPainter();
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 240, s.height / 116);
    final p = Paint()..isAntiAlias = true;
    void poly(int color, List<Offset> points) => _polygon(c, p, color, points);
    p.color = const Color(0xFF84B9AB);
    c.drawOval(const Rect.fromLTWH(12, 103, 216, 7), p);
    for (var i = 0; i < 4; i++) {
      final x = 27.0 + i * 38;
      poly(i.isEven ? 0xFFE9D0A0 : 0xFFB4D4C0, [
        Offset(x, 45),
        Offset(x + 30, 35),
        Offset(x + 42, 42),
        Offset(x + 12, 52),
      ]);
      poly(i.isEven ? 0xFFA58B5C : 0xFF346B58, [
        Offset(x, 45),
        Offset(x + 12, 52),
        Offset(x + 12, 79),
        Offset(x, 72),
      ]);
      poly(i.isEven ? 0xFFCFB47F : 0xFF80AD98, [
        Offset(x + 12, 52),
        Offset(x + 42, 42),
        Offset(x + 42, 69),
        Offset(x + 12, 79),
      ]);
    }
    for (var i = 0; i < 3; i++) {
      final x = 46.0 + i * 38;
      poly(0xFFF0DCB4, [
        Offset(x, 24),
        Offset(x + 30, 14),
        Offset(x + 42, 21),
        Offset(x + 12, 31),
      ]);
      poly(0xFFAE9360, [
        Offset(x, 24),
        Offset(x + 12, 31),
        Offset(x + 12, 53),
        Offset(x, 46),
      ]);
      poly(i.isEven ? 0xFFD2B781 : 0xFF83B39D, [
        Offset(x + 12, 31),
        Offset(x + 42, 21),
        Offset(x + 42, 43),
        Offset(x + 12, 53),
      ]);
    }
    poly(0xFFEFE7D5, const [
      Offset(183, 33),
      Offset(207, 24),
      Offset(220, 32),
      Offset(220, 73),
      Offset(183, 85),
    ]);
    poly(0xFF286457, const [
      Offset(189, 39),
      Offset(214, 31),
      Offset(214, 41),
      Offset(189, 50),
    ]);
    p.color = const Color(0xFF527363);
    p.strokeWidth = 3;
    c.drawLine(const Offset(204, 24), const Offset(204, 9), p);
    poly(0xFFBDA473, const [Offset(204, 9), Offset(220, 13), Offset(204, 18)]);
    poly(0xFFF1DFBC, const [
      Offset(7, 78),
      Offset(220, 63),
      Offset(238, 73),
      Offset(209, 101),
      Offset(44, 111),
    ]);
    poly(0xFFB49A6B, const [
      Offset(17, 90),
      Offset(225, 76),
      Offset(209, 101),
      Offset(44, 111),
    ]);
    poly(0xFF315E4D, const [
      Offset(27, 99),
      Offset(215, 88),
      Offset(209, 101),
      Offset(44, 111),
    ]);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _TradeShipPainter oldDelegate) => false;
}

/// Transparent local commodity artwork. Unknown commodities use the
/// established container art.
