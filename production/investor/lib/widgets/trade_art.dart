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
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 54),
          padding: const EdgeInsets.fromLTRB(16, 58, 16, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFF155A49), Color(0xFF06392F)]),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(copy.demoInvitationTitle, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white)),
            const SizedBox(height: 5),
            Text(copy.demoInvitationBody, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFFCADDD1))),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('try-demo'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE5D0A6),
                foregroundColor: const Color(0xFF073F35)),
              onPressed: onPressed,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(copy.tryTheDemo), const SizedBox(width: 8), const Icon(Icons.arrow_forward, size: 16),
              ]),
            ),
          ]),
        ),
        const Positioned(top: 0, left: 0, right: 0,
          child: Center(child: ExcludeSemantics(child: SizedBox(
            width: 230, height: 112, child: CustomPaint(painter: _TradeShipPainter()),
          )))),
      ]),
    ));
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
    c.save(); c.scale(s.width / 240, s.height / 116);
    final p = Paint()..isAntiAlias = true;
    void poly(int color, List<Offset> points) => _polygon(c, p, color, points);
    p.color = const Color(0xFF84B9AB);
    c.drawOval(const Rect.fromLTWH(12, 103, 216, 7), p);
    for (var i = 0; i < 4; i++) {
      final x = 27.0 + i * 38;
      poly(i.isEven ? 0xFFE9D0A0 : 0xFFB4D4C0, [Offset(x, 45), Offset(x+30, 35), Offset(x+42, 42), Offset(x+12, 52)]);
      poly(i.isEven ? 0xFFA58B5C : 0xFF346B58, [Offset(x,45), Offset(x+12,52), Offset(x+12,79), Offset(x,72)]);
      poly(i.isEven ? 0xFFCFB47F : 0xFF80AD98, [Offset(x+12,52), Offset(x+42,42), Offset(x+42,69), Offset(x+12,79)]);
    }
    for (var i=0; i<3; i++) {
      final x=46.0+i*38;
      poly(0xFFF0DCB4,[Offset(x,24),Offset(x+30,14),Offset(x+42,21),Offset(x+12,31)]);
      poly(0xFFAE9360,[Offset(x,24),Offset(x+12,31),Offset(x+12,53),Offset(x,46)]);
      poly(i.isEven?0xFFD2B781:0xFF83B39D,[Offset(x+12,31),Offset(x+42,21),Offset(x+42,43),Offset(x+12,53)]);
    }
    poly(0xFFEFE7D5,const [Offset(183,33),Offset(207,24),Offset(220,32),Offset(220,73),Offset(183,85)]);
    poly(0xFF286457,const [Offset(189,39),Offset(214,31),Offset(214,41),Offset(189,50)]);
    p.color=const Color(0xFF527363); p.strokeWidth=3;
    c.drawLine(const Offset(204,24),const Offset(204,9),p);
    poly(0xFFBDA473,const [Offset(204,9),Offset(220,13),Offset(204,18)]);
    poly(0xFFF1DFBC,const [Offset(7,78),Offset(220,63),Offset(238,73),Offset(209,101),Offset(44,111)]);
    poly(0xFFB49A6B,const [Offset(17,90),Offset(225,76),Offset(209,101),Offset(44,111)]);
    poly(0xFF315E4D,const [Offset(27,99),Offset(215,88),Offset(209,101),Offset(44,111)]);
    c.restore();
  }
  @override
  bool shouldRepaint(covariant _TradeShipPainter oldDelegate) => false;
}

/// Locally drawn commodity artwork on a deliberate pastel tile, not a
/// fetched photograph. Unknown commodities use the established container art.
class CommodityArt extends StatelessWidget {
  const CommodityArt({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    final lower = name.toLowerCase();
    final kind = RegExp(r'rice|grain|wheat').hasMatch(lower) ? 0 :
      RegExp(r'coffee|spice|pepper|cardamom').hasMatch(lower) ? 1 :
      RegExp(r'cotton|textile|fabric|towel').hasMatch(lower) ? 2 : 3;
    return ExcludeSemantics(child: Container(
      width: 84, height: 84,
      decoration: BoxDecoration(
        color: [const Color(0xFFF1EBDD), const Color(0xFFEEE5DC), const Color(0xFFE5ECE5), const Color(0xFFE5ECE5)][kind],
        borderRadius: BorderRadius.circular(12),
      ),
      child: kind == 3 ? const Center(child: ShehnatIllustration(ShehnatArt.container,size: 68)) :
        CustomPaint(painter: _CommodityPainter(kind)),
    ));
  }
}

class _CommodityPainter extends CustomPainter {
  const _CommodityPainter(this.kind);
  final int kind;
  @override
  void paint(Canvas c, Size s) {
    c.save(); c.scale(s.width/90,s.height/90);
    final p=Paint()..isAntiAlias=true;
    p.color=const Color(0x227A644B);
    c.drawOval(const Rect.fromLTWH(14,72,62,8),p);
    if (kind==2) {
      for (var i=0;i<3;i++) {
        final y=55.0-i*18;
        p.color=Color([0xFF568B77,0xFFC9B58F,0xFF87AB9A][i]);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(17,y,48,19),const Radius.circular(4)),p);
        p.color=Color([0xFF9FC2B1,0xFFE7D8B8,0xFFC1D7CA][i]);
        c.drawOval(Rect.fromLTWH(52,y,24,19),p);
        p.color=const Color(0xFF5A7869);
        c.drawOval(Rect.fromLTWH(60,y+6,8,7),p);
      }
    } else {
      p.color=const Color(0xFFBA9B6D);
      final bag=Path()..moveTo(25,30)..quadraticBezierTo(12,61,24,71)
        ..quadraticBezierTo(45,85,66,71)..quadraticBezierTo(78,61,64,30)..close();
      c.drawPath(bag,p);
      p.color=kind==0?const Color(0xFFEEE1BA):const Color(0xFF79543C);
      c.drawOval(const Rect.fromLTWH(22,19,45,24),p);
      for(var i=0;i<24;i++){
        final x=29.0+(i%6)*5.8, y=25.0+(i~/6)*4;
        c.save(); c.translate(x,y); c.rotate(i.isEven?-.5:.5);
        p.color=kind==0?const Color(0xFFFFF5D8):const Color(0xFFA27753);
        c.drawOval(Rect.fromCenter(center:Offset.zero,width:kind==0?6:5,height:kind==0?2.3:8),p);
        c.restore();
      }
      p.color=const Color(0xFF8F704C); p.strokeWidth=3; p.style=PaintingStyle.stroke;
      c.drawPath(Path()..moveTo(24,39)..quadraticBezierTo(45,48,66,39),p);
      p.style=PaintingStyle.fill;
    }
    c.restore();
  }
  @override
  bool shouldRepaint(covariant _CommodityPainter oldDelegate)=>oldDelegate.kind!=kind;
}
