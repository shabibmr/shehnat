import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';

/// The transparent vector ship overlaps the upper edge; its allocated top
/// space avoids clipping or covering adjacent content in a scrolling page.
class DemoInvitationCard extends StatelessWidget {
  const DemoInvitationCard({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final tokens = ShehnatTokens.of(context);
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 54),
          padding: const EdgeInsets.fromLTRB(16, 58, 16, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: tokens.surface,
            border: Border.all(color: tokens.line),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(copy.demoInvitationTitle, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: tokens.ink)),
            const SizedBox(height: 5),
            Text(copy.demoInvitationBody, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted)),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('try-demo'),
              style: FilledButton.styleFrom(backgroundColor: tokens.primary,
                foregroundColor: tokens.onPrimary),
              onPressed: onPressed,
              child: Text(copy.tryTheDemo, textAlign: TextAlign.center),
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

/// Locally drawn, transparent commodity art. Names choose decorative imagery
/// only; they never establish product category or evidence of actual goods.
/// Decoration only: known category names take precedence over titles.
InvestorDimension? commodityDimension(String name,{String? categoryName}) {
  InvestorDimension? match(String value) {
    final words=value.toLowerCase().split(RegExp(r'[^a-z]+')).toSet();
    bool has(Set<String> terms)=>words.any(terms.contains);
    if(has({'coffee','tea'}))return InvestorDimension.coffeeTea;
    if(has({'spice','spices','pepper','cardamom','cumin','turmeric'}))return InvestorDimension.spices;
    if(has({'cotton','textile','textiles','fabric','fabrics','towel','towels'}))return InvestorDimension.textiles;
    if(has({'rice','grain','grains','wheat','maize','barley'}))return InvestorDimension.grains;
    if(has({'pulse','pulses','lentil','lentils','chickpea','chickpeas','beans'}))return InvestorDimension.pulses;
    if(has({'oil','oils','oilseed','oilseeds'}))return InvestorDimension.oils;
    if(has({'fruit','fruits','apple','apples','orange','oranges','mango','mangoes'}))return InvestorDimension.fruit;
    return null;
  }
  return match(categoryName??'')??match(name);
}
class CommodityArt extends StatelessWidget {
  const CommodityArt({super.key,required this.name,this.categoryName,this.size=84});
  final String name;
  final String? categoryName;
  final double size;
  @override
  Widget build(BuildContext context){
    final art=commodityDimension(name,categoryName:categoryName);
    final originalKind=switch(art){
      InvestorDimension.grains=>0,
      InvestorDimension.spices=>1,
      InvestorDimension.textiles=>2,
      _=>null,
    };
    if(originalKind!=null){
      return ExcludeSemantics(child:SizedBox.square(dimension:size,
        child:CustomPaint(painter:_CommodityPainter(originalKind,InvestorDimensionsPalette.of(context)))));
    }
    return art==null?ShehnatIllustration(ShehnatArt.container,size:size):InvestorDimensionArt(art,size:size);
  }
}

class _CommodityPainter extends CustomPainter {
  const _CommodityPainter(this.kind, this.palette);
  final int kind;
  final InvestorDimensionsPalette palette;
  @override
  void paint(Canvas c, Size s) {
    c.save(); c.scale(s.width/90,s.height/90);
    final p=Paint()..isAntiAlias=true;
    p.color=palette.edge.withValues(alpha: .14);
    c.drawOval(const Rect.fromLTWH(14,72,62,8),p);
    if (kind==2) {
      for (var i=0;i<3;i++) {
        final y=55.0-i*18;
        p.color=[palette.right,palette.accent,palette.left][i];
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(17,y,48,19),const Radius.circular(4)),p);
        p.color=[palette.top,palette.paper,palette.top][i];
        c.drawOval(Rect.fromLTWH(52,y,24,19),p);
        p.color=palette.edge;
        c.drawOval(Rect.fromLTWH(60,y+6,8,7),p);
      }
    } else {
      p.color=palette.accentSide;
      final bag=Path()..moveTo(25,30)..quadraticBezierTo(12,61,24,71)
        ..quadraticBezierTo(45,85,66,71)..quadraticBezierTo(78,61,64,30)..close();
      c.drawPath(bag,p);
      p.color=kind==0?palette.paper:palette.accentSide;
      c.drawOval(const Rect.fromLTWH(22,19,45,24),p);
      for(var i=0;i<24;i++){
        final x=29.0+(i%6)*5.8, y=25.0+(i~/6)*4;
        c.save(); c.translate(x,y); c.rotate(i.isEven?-.5:.5);
        p.color=kind==0?palette.paper:palette.accent;
        c.drawOval(Rect.fromCenter(center:Offset.zero,width:kind==0?6:5,height:kind==0?2.3:8),p);
        c.restore();
      }
      p.color=palette.edge; p.strokeWidth=3; p.style=PaintingStyle.stroke;
      c.drawPath(Path()..moveTo(24,39)..quadraticBezierTo(45,48,66,39),p);
      p.style=PaintingStyle.fill;
    }
    c.restore();
  }
  @override
  bool shouldRepaint(covariant _CommodityPainter oldDelegate)=>oldDelegate.kind!=kind || oldDelegate.palette.dark!=palette.dark;
}
