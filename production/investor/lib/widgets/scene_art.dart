import 'package:material_ui/material_ui.dart';

/// Decorative trade scene for an opportunity, chosen from its goods.
class SceneArt extends StatelessWidget {
  const SceneArt({super.key, required this.name});
  final String name;

  static const aspectRatio = 360 / 132;

  @override
  Widget build(BuildContext context) {
    final lower = name.toLowerCase();
    final scene = RegExp(r'rice|grain|wheat').hasMatch(lower)
        ? _Scene.rice
        : RegExp(r'coffee|cocoa|spice|pepper|cardamom').hasMatch(lower)
        ? _Scene.coffee
        : RegExp(r'cotton|textile|fabric|towel').hasMatch(lower)
        ? _Scene.cotton
        : _Scene.ship;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: CustomPaint(painter: _ScenePainter(scene)),
      ),
    );
  }
}

enum _Scene { rice, coffee, cotton, ship }

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);
  final _Scene scene;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / 360, size.height / 132);
    switch (scene) {
      case _Scene.rice:
        _rice(canvas);
      case _Scene.coffee:
        _coffee(canvas);
      case _Scene.cotton:
        _cotton(canvas);
      case _Scene.ship:
        _ship(canvas);
    }
    canvas.restore();
  }

  static Paint _fill(int color) => Paint()..color = Color(color);
  static Paint _line(int color, double width) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  static void _rect(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    int color, [
    double radius = 0,
  ]) => c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)),
    _fill(color),
  );

  static void _oval(
    Canvas c,
    double x,
    double y,
    double rx,
    double ry,
    Paint paint,
  ) => c.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
    paint,
  );

  static void _poly(Canvas c, List<double> p, int color) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i], p[i + 1]);
    }
    c.drawPath(path..close(), _fill(color));
  }

  /// A hill: two joined curves across the frame, filled to the bottom.
  static void _hill(
    Canvas c,
    double y0,
    double cx,
    double cy,
    double mx,
    double my,
    double y1,
    int color,
  ) {
    final crest = Path()
      ..moveTo(0, y0)
      ..quadraticBezierTo(cx, cy, mx, my)
      ..quadraticBezierTo(2 * mx - cx, 2 * my - cy, 360, y1);
    c.drawPath(
      Path.from(crest)
        ..lineTo(360, 132)
        ..lineTo(0, 132)
        ..close(),
      _fill(color),
    );
  }

  static void _sack(Canvas c, double x, double y, int body, int fill, int tie) {
    // x, y: centre of the sack's mouth.
    final path = Path()
      ..moveTo(x - 27, y)
      ..quadraticBezierTo(x - 49, y + 40, x - 25, y + 48)
      ..quadraticBezierTo(x + 1, y + 56, x + 25, y + 48)
      ..quadraticBezierTo(x + 47, y + 40, x + 27, y)
      ..close();
    c.drawPath(path, _fill(body));
    _oval(c, x, y, 27, 11, _fill(fill));
    c.drawPath(
      Path()
        ..moveTo(x - 27, y + 6)
        ..quadraticBezierTo(x, y + 18, x + 27, y + 6),
      _line(tie, 3),
    );
  }

  void _rice(Canvas c) {
    _rect(c, 0, 0, 360, 132, 0xFFE7EDE8);
    c.drawCircle(const Offset(66, 46), 24, _fill(0xFFBD9E41));
    _hill(c, 74, 70, 42, 150, 66, 52, 0xFF9FC2B1);
    _hill(c, 92, 90, 62, 190, 86, 72, 0xFF568B77);
    _hill(c, 108, 100, 84, 200, 106, 96, 0xFF176D62);
    _hill(c, 122, 120, 104, 230, 122, 116, 0xFF06503A);
    _sack(c, 297, 76, 0xFFC9B58F, 0xFFFFF5D8, 0xFF7A644B);
    c.drawLine(
      const Offset(284, 104),
      const Offset(310, 104),
      _line(0xFF7A644B, 2.5),
    );
  }

  void _coffee(Canvas c) {
    _rect(c, 0, 0, 360, 132, 0xFFE7EDE8);
    c.drawCircle(const Offset(292, 42), 22, _fill(0xFFBD9E41));
    _poly(c, [0, 96, 74, 36, 128, 76, 196, 28, 286, 98], 0xFF9FC2B1);
    _poly(c, [
      86,
      102,
      172,
      60,
      232,
      94,
      304,
      54,
      360,
      90,
      360,
      132,
      86,
      132,
    ], 0xFF568B77);
    _hill(c, 100, 120, 78, 210, 104, 96, 0xFF176D62);
    for (final (x, y) in const [
      (150.0, 110.0),
      (176.0, 104.0),
      (204.0, 114.0),
      (232.0, 106.0),
      (262.0, 116.0),
      (292.0, 108.0),
      (322.0, 116.0),
      (348.0, 106.0),
    ]) {
      c.drawCircle(Offset(x, y), 9, _fill(0xFF06503A));
      c.drawCircle(Offset(x - 3, y - 2), 2, _fill(0xFFB33A36));
      c.drawCircle(Offset(x + 4, y + 3), 2, _fill(0xFFB33A36));
    }
    _sack(c, 59, 74, 0xFFBA9B6D, 0xFF79543C, 0xFF8F704C);
    for (var i = 0; i < 6; i++) {
      c
        ..save()
        ..translate(42 + i * 7.0, 71 + (i % 2) * 5.0)
        ..rotate(i.isOdd ? .52 : -.52);
      _oval(c, 0, 0, 3, 4.5, _fill(0xFFA27753));
      c.restore();
    }
  }

  void _cotton(Canvas c) {
    _rect(c, 0, 0, 360, 132, 0xFFE7EDE8);
    c.drawCircle(const Offset(180, 44), 24, _fill(0xFFBD9E41));
    _hill(c, 100, 90, 76, 180, 96, 88, 0xFF9FC2B1);
    _rect(c, 0, 114, 360, 18, 0xFF06503A);
    for (final (x, y) in const [(36.0, 70.0), (66.0, 88.0), (100.0, 62.0)]) {
      c.drawLine(Offset(x, y + 6), Offset(x, 132), _line(0xFF7A644B, 2));
      for (final (dx, dy) in const [
        (-6.0, 0.0),
        (6.0, 0.0),
        (0.0, -6.0),
        (0.0, 3.0),
      ]) {
        c.drawCircle(Offset(x + dx, y + dy), 7, _fill(0xFFFFFFFF));
      }
    }
    for (final (x, y, body, end) in const [
      (216.0, 84.0, 0xFF06503A, 0xFF75B8A5),
      (204.0, 55.0, 0xFFC9B58F, 0xFFF3EBD6),
      (222.0, 26.0, 0xFF568B77, 0xFFC1D7CA),
    ]) {
      _rect(c, x, y, 96, 30, body, 6);
      _oval(c, x + 94, y + 15, 14, 15, _fill(end));
      _oval(c, x + 94, y + 15, 8, 9, _line(0xFF5A7869, 1.5));
      _oval(c, x + 94, y + 15, 3, 3.5, _fill(0xFF5A7869));
    }
  }

  void _ship(Canvas c) {
    _rect(c, 0, 0, 360, 132, 0xFF043B2B);
    const sun = Offset(262, 44);
    c.drawCircle(sun, 44, _line(0x73BD9E41, .75));
    c.drawCircle(sun, 30, _fill(0xFFBD9E41));
    _poly(c, [0, 76, 46, 50, 78, 66, 128, 38, 182, 76], 0xFF0A4A37);
    _poly(c, [
      190,
      76,
      252,
      58,
      292,
      70,
      330,
      52,
      360,
      66,
      360,
      76,
    ], 0xFF0A4A37);
    _rect(c, 0, 76, 360, 56, 0xFF06503A);
    for (final (x, y, color) in const [
      (70.0, 79.0, 0xFFE7EDE8),
      (92.0, 79.0, 0xFFBD9E41),
      (114.0, 79.0, 0xFF328D80),
      (136.0, 79.0, 0xFF75B8A5),
      (158.0, 79.0, 0xFFD6A63D),
      (180.0, 79.0, 0xFFE7EDE8),
      (81.0, 65.0, 0xFF75B8A5),
      (103.0, 65.0, 0xFFE7EDE8),
      (125.0, 65.0, 0xFFD6A63D),
      (147.0, 65.0, 0xFF328D80),
      (169.0, 65.0, 0xFFBD9E41),
    ]) {
      _rect(c, x, y, 21, 13, color);
    }
    _rect(c, 236, 54, 22, 38, 0xFFF7F8F5);
    _rect(c, 242, 44, 7, 10, 0xFFBD9E41);
    _poly(c, [50, 92, 288, 92, 268, 114, 72, 114], 0xFF021F17);
    _poly(c, [50, 92, 288, 92, 285, 96, 54, 96], 0xFFBD9E41);
    final waves = _line(0x8CBD9E41, 1);
    for (final (x, y, w) in const [
      (20.0, 122.0, 70.0),
      (196.0, 121.0, 96.0),
      (112.0, 127.0, 52.0),
    ]) {
      c.drawLine(Offset(x, y), Offset(x + w, y), waves);
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) =>
      oldDelegate.scene != scene;
}
