import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Investor-owned extension of the original 120-unit Dimensions art language.
/// The twelve original shared variants are not replaced or recolored here.
/// Semantic face roles describe geometry, never financial or account status.
@immutable
class InvestorDimensionsPalette {
  const InvestorDimensionsPalette({
    required this.top, required this.left, required this.right,
    required this.accent, required this.accentSide, required this.paper,
    required this.edge, required this.dark,
  });

  factory InvestorDimensionsPalette.of(BuildContext context, {bool onSignature = false}) {
    final tokens = ShehnatTokens.of(context);
    final surface = onSignature ? tokens.signatureBg : tokens.surface;
    final dark = surface.computeLuminance() < .20;
    return dark
        ? const InvestorDimensionsPalette(
            top: Color(0xFFACD7BD), left: Color(0xFF69A691),
            right: Color(0xFF337D68), accent: Color(0xFFF0C96A),
            accentSide: Color(0xFFBD9E41), paper: Color(0xFFE0F2E9),
            edge: Color(0xFFDBE8C8), dark: true)
        : const InvestorDimensionsPalette(
            top: Color(0xFF75B8A5), left: Color(0xFF328D80),
            right: Color(0xFF176D62), accent: Color(0xFFD6A63D),
            accentSide: Color(0xFF9D6825), paper: Color(0xFFE3CA90),
            edge: Color(0xFF263C43), dark: false);
  }

  final Color top, left, right, accent, accentSide, paper, edge;
  final bool dark;
}

enum InvestorDimension {
  guide, learning, demoJourney,
  registration, privacy, security, correction, pending,
  grains, spices, coffeeTea, oils, fruit, textiles, pulses,
  warehouse, truck, port, destination,
  contribution, statement, settlement, profitLoss, equity, treasury,
  empty, success, recovery,
}

/// Transparent, locally drawn artwork. The host supplies a meaningful label.
/// New variants are visual concepts, not evidence of trade/approval/settlement.
class InvestorDimensionArt extends StatelessWidget {
  const InvestorDimensionArt(this.art, {super.key, this.size = 88,
    this.enabled = true, this.onSignature = false});
  final InvestorDimension art;
  final double size;
  final bool enabled, onSignature;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Opacity(
      opacity: enabled ? 1 : .45,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _InvestorDimensionPainter(
            art, InvestorDimensionsPalette.of(context, onSignature: onSignature)),
        ),
      ),
    ),
  );
}

class _InvestorDimensionPainter extends CustomPainter {
  const _InvestorDimensionPainter(this.art, this.colors);
  final InvestorDimension art;
  final InvestorDimensionsPalette colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);
    final paint = Paint()..isAntiAlias = true;
    void draw(Path path, Color fill) {
      paint..style = PaintingStyle.fill..color = fill;
      canvas.drawPath(path, paint);
      paint..style = PaintingStyle.stroke
        ..strokeWidth = colors.dark ? 1.7 : 1.1
        ..strokeJoin = StrokeJoin.round..color = colors.edge;
      canvas.drawPath(path, paint);
    }
    void poly(Color fill, List<Offset> points) =>
        draw(Path()..addPolygon(points, true), fill);
    void oval(double x, double y, double w, double h, Color fill) =>
        draw(Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h)), fill);
    // Common three-plane construction; all geometry stays inside the viewbox.
    void block(double x, double y, double w, double h, {bool gold = false}) {
      final top = gold ? colors.accent : colors.top;
      final left = gold ? colors.accentSide : colors.left;
      final right = gold ? colors.paper : colors.right;
      poly(top, [Offset(x,y),Offset(x+w,y-w*.25),Offset(x+w+12,y-w*.25+8),Offset(x+12,y+8)]);
      poly(left, [Offset(x,y),Offset(x+12,y+8),Offset(x+12,y+h+8),Offset(x,y+h)]);
      poly(right, [Offset(x+12,y+8),Offset(x+w+12,y-w*.25+8),Offset(x+w+12,y-w*.25+h+8),Offset(x+12,y+h+8)]);
    }
    void base() => block(15, 83, 78, 9);
    void book() {
      poly(colors.left, const [Offset(17,35),Offset(56,46),Offset(56,91),Offset(17,79)]);
      poly(colors.right, const [Offset(56,46),Offset(99,27),Offset(99,73),Offset(56,91)]);
      poly(colors.paper, const [Offset(21,29),Offset(56,39),Offset(56,83),Offset(21,72)]);
      poly(colors.top, const [Offset(56,39),Offset(95,20),Offset(95,65),Offset(56,83)]);
      for (var y = 43.0; y < 70; y += 10) {
        poly(colors.left, [Offset(27,y),Offset(48,y+5),Offset(48,y+8),Offset(27,y+3)]);
      }
    }
    void sheet() {
      block(25, 38, 62, 55);
      poly(colors.paper, const [Offset(40,43),Offset(96,29),Offset(96,81),Offset(40,95)]);
      for (var y = 51.0; y < 82; y += 12) {
        poly(colors.left, [Offset(48,y),Offset(86,y-10),Offset(86,y-6),Offset(48,y+4)]);
      }
    }
    void coin(double x, double y) {
      oval(x,y+5,34,15,colors.accentSide);
      oval(x,y,34,15,colors.accent);
      oval(x,y,22,9,colors.paper);
    }
    void marker(double x, double y, int mark) {
      oval(x+3,y+3,34,34,colors.right);
      oval(x,y,34,34,colors.accent);
      if (mark == 0) {
        poly(colors.edge, [Offset(x-11,y),Offset(x-6,y-5),Offset(x-1,y+1),Offset(x+8,y-10),Offset(x+12,y-5),Offset(x-1,y+9)]);
      } else if (mark == 1) {
        poly(colors.edge, [Offset(x-2,y-11),Offset(x+2,y-11),Offset(x+2,y-1),Offset(x+10,y+3),Offset(x+8,y+7),Offset(x-2,y+2)]);
      } else {
        poly(colors.edge, [Offset(x-3,y-10),Offset(x+3,y-10),Offset(x+2,y+2),Offset(x-2,y+2)]);
        oval(x,y+8,5,5,colors.edge);
      }
    }
    switch (art) {
      case InvestorDimension.guide:
      case InvestorDimension.learning:
        book();
        if (art == InvestorDimension.learning) marker(87,73,0);
        break;
      case InvestorDimension.demoJourney:
        base(); block(19,53,36,24); block(60,44,30,24,gold:true);
        oval(91,29,16,16,colors.paper);
        break;
      case InvestorDimension.registration:
      case InvestorDimension.statement:
      case InvestorDimension.contribution:
      case InvestorDimension.correction:
      case InvestorDimension.recovery:
        sheet();
        if (art == InvestorDimension.registration) oval(78,35,22,22,colors.top);
        if (art == InvestorDimension.contribution) coin(84,87);
        if (art == InvestorDimension.correction) marker(84,86,2);
        if (art == InvestorDimension.recovery) marker(84,86,1);
        break;
      case InvestorDimension.privacy:
      case InvestorDimension.security:
        poly(colors.right,const [Offset(58,13),Offset(97,28),Offset(97,67),Offset(58,103),Offset(20,67),Offset(20,28)]);
        poly(colors.top,const [Offset(54,20),Offset(87,33),Offset(87,64),Offset(54,94),Offset(27,64),Offset(27,33)]);
        block(39,50,27,24,gold:true);
        if (art == InvestorDimension.privacy) oval(55,59,8,12,colors.edge);
        break;
      case InvestorDimension.pending:
        base(); marker(59,54,1);
        break;
      case InvestorDimension.success:
        base(); marker(59,54,0);
        break;
      case InvestorDimension.empty:
        base();
        poly(colors.left,const [Offset(22,46),Offset(51,60),Offset(51,87),Offset(22,72)]);
        poly(colors.right,const [Offset(51,60),Offset(96,45),Offset(96,72),Offset(51,87)]);
        poly(colors.edge,const [Offset(22,46),Offset(67,31),Offset(96,45),Offset(51,60)]);
        break;
      case InvestorDimension.grains:
      case InvestorDimension.spices:
      case InvestorDimension.coffeeTea:
      case InvestorDimension.pulses:
        block(25,48,57,38,gold:art == InvestorDimension.grains);
        final hue = art == InvestorDimension.coffeeTea ? colors.accentSide :
            art == InvestorDimension.spices ? colors.accent :
            art == InvestorDimension.pulses ? colors.left : colors.paper;
        oval(60,43,61,26,hue);
        for (var i = 0; i < 12; i++) {
          oval(39.0 + (i%4)*13, 37.0 + (i~/4)*6,
              art == InvestorDimension.grains ? 9 : 6, 4, colors.paper);
        }
        break;
      case InvestorDimension.oils:
        block(33,40,37,53,gold:true); block(43,23,19,12);
        break;
      case InvestorDimension.fruit:
        base();
        for (final p in const [Offset(42,58),Offset(72,52),Offset(61,73)]) {
          oval(p.dx,p.dy,30,31,colors.accent);
          poly(colors.top,[Offset(p.dx,p.dy-13),Offset(p.dx+12,p.dy-21),Offset(p.dx+14,p.dy-13)]);
        }
        break;
      case InvestorDimension.textiles:
        block(23,72,58,13); block(23,56,58,13,gold:true); block(23,40,58,13);
        break;
      case InvestorDimension.warehouse:
        base(); block(21,44,67,35);
        poly(colors.top,const [Offset(18,43),Offset(59,17),Offset(103,37),Offset(63,62)]);
        poly(colors.edge,const [Offset(48,65),Offset(80,56),Offset(80,83),Offset(48,91)]);
        break;
      case InvestorDimension.truck:
        base(); block(17,44,49,28); block(72,49,22,22,gold:true);
        oval(39,87,17,17,colors.edge); oval(86,76,17,17,colors.edge);
        break;
      case InvestorDimension.port:
        base(); block(16,54,32,25,gold:true);
        block(77,26,9,55); block(48,24,39,7);
        poly(colors.edge,const [Offset(54,31),Offset(57,30),Offset(57,58),Offset(54,59)]);
        break;
      case InvestorDimension.destination:
        base(); oval(60,40,42,42,colors.accent);
        poly(colors.accent,const [Offset(43,49),Offset(77,49),Offset(60,81)]);
        oval(60,40,15,15,colors.paper);
        break;
      case InvestorDimension.settlement:
        sheet(); coin(84,83); coin(84,72);
        break;
      case InvestorDimension.profitLoss:
        // Two signed outcomes, deliberately no ascending performance graph.
        base(); coin(38,61); coin(78,51);
        poly(colors.edge,const [Offset(31,61),Offset(45,61),Offset(45,64),Offset(31,64)]);
        poly(colors.edge,const [Offset(76,45),Offset(80,45),Offset(80,50),Offset(85,50),Offset(85,54),Offset(80,54),Offset(80,59),Offset(76,59),Offset(76,54),Offset(71,54),Offset(71,50),Offset(76,50)]);
        break;
      case InvestorDimension.equity:
        base(); block(18,54,31,25); block(56,43,34,25,gold:true);
        break;
      case InvestorDimension.treasury:
        base(); block(27,41,58,42); coin(67,62); coin(67,51);
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InvestorDimensionPainter oldDelegate) =>
      art != oldDelegate.art || colors.dark != oldDelegate.colors.dark;
}
