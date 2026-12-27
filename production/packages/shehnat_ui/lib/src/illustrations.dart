// Original SHEHNAT Dimensions vector geometry. Matching transparent SVG
// source files are in assets/illustrations; no runtime SVG decoder required.
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

enum ShehnatArt { home, shipment, container, portfolio, wallet, profile, addFunds, withdraw, verification, documents, bank, notification, investments }

/// Decorative only. The containing labelled control or screen owns semantics.
class ShehnatIllustration extends StatelessWidget {
  const ShehnatIllustration(this.art, {super.key, this.size = 48,
    this.enabled = true, this.onDark = false});
  final ShehnatArt art;
  final double size;
  final bool enabled;
  final bool onDark;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Opacity(
      opacity: enabled ? 1 : 0.45,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _DimensionsPainter(art, onDark || Theme.of(context).brightness == Brightness.dark)),
      ),
    ),
  );
}

class _DimensionsPainter extends CustomPainter {
  const _DimensionsPainter(this.art, this.onDark);
  final ShehnatArt art;
  final bool onDark;
  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);
    final paint = ui.Paint()..isAntiAlias = true;
    for (final shape in _art[art]!) {
      paint.color = ui.Color(shape.color);
      paint.style = ui.PaintingStyle.fill;
      final p = shape.xy;
      if (shape.ellipse) {
        final oval = ui.Rect.fromCenter(center: ui.Offset(p[0], p[1]),
          width: p[2] * 2, height: p[3] * 2);
        canvas.drawOval(oval, paint);
        _edge(paint);
        canvas.drawOval(oval, paint);
      } else {
        final path = ui.Path()..moveTo(p[0], p[1]);
        for (var i = 2; i < p.length; i += 2) {
          path.lineTo(p[i], p[i + 1]);
        }
        path.close();
        canvas.drawPath(path, paint);
        _edge(paint);
        canvas.drawPath(path, paint);
      }
    }
    canvas.restore();
  }

  void _edge(ui.Paint paint) {
    paint.style = ui.PaintingStyle.stroke;
    paint.strokeWidth = onDark ? 1.7 : 1.1;
    paint.strokeJoin = ui.StrokeJoin.round;
    paint.color = onDark ? const ui.Color(0xFFDBE8C8) : const ui.Color(0xFF263C43);
  }

  @override
  bool shouldRepaint(covariant _DimensionsPainter oldDelegate) =>
      art != oldDelegate.art || onDark != oldDelegate.onDark;
}

class _Shape {
  const _Shape(this.color, this.xy, {this.ellipse = false});
  final int color;
  final List<double> xy;
  final bool ellipse;
}

const _art = <ShehnatArt, List<_Shape>>{
  ShehnatArt.home: [
    _Shape(0xFF75B8A5, [26, 49, 71, 34, 86, 41.5, 41, 56.5]),
    _Shape(0xFF328D80, [26, 49, 41, 56.5, 41, 91.5, 26, 84]),
    _Shape(0xFF176D62, [41, 56.5, 86, 41.5, 86, 76.5, 41, 91.5]),
    _Shape(0xFF173D46, [18, 48, 52, 17, 91, 34, 58, 66]),
    _Shape(0xFF328D80, [18, 48, 52, 17, 58, 30, 30, 55]),
    _Shape(0xFF176D62, [52, 17, 91, 34, 96, 43, 58, 30]),
    _Shape(0xFFD6A63D, [62, 62, 76, 57, 76, 80, 62, 85]),
    _Shape(0xFF8FBCAA, [36, 59, 45, 63, 45, 73, 36, 69]),
  ],
  ShehnatArt.shipment: [
    _Shape(0xFF328D80, [7, 66, 76, 46, 114, 62, 47, 88]),
    _Shape(0xFF173D46, [7, 66, 47, 88, 114, 62, 103, 84, 48, 103, 19, 87]),
    _Shape(0xFF176D62, [7, 66, 47, 88, 48, 103, 19, 87]),
    _Shape(0xFF75B8A5, [24, 42, 47, 33, 56, 37.5, 33, 46.5]),
    _Shape(0xFF328D80, [24, 42, 33, 46.5, 33, 67.5, 24, 63]),
    _Shape(0xFF176D62, [33, 46.5, 56, 37.5, 56, 58.5, 33, 67.5]),
    _Shape(0xFFF0C96A, [52, 34, 75, 25, 84, 29.5, 61, 38.5]),
    _Shape(0xFFD6A63D, [52, 34, 61, 38.5, 61, 59.5, 52, 55]),
    _Shape(0xFF9D6825, [61, 38.5, 84, 29.5, 84, 50.5, 61, 59.5]),
    _Shape(0xFF75B8A5, [40, 19, 61, 10, 70, 14.5, 49, 23.5]),
    _Shape(0xFF328D80, [40, 19, 49, 23.5, 49, 42.5, 40, 38]),
    _Shape(0xFF176D62, [49, 23.5, 70, 14.5, 70, 33.5, 49, 42.5]),
    _Shape(0xFFD1E5C8, [78, 24, 94, 16, 102, 20, 86, 28]),
    _Shape(0xFF8FBCAA, [78, 24, 86, 28, 86, 66, 78, 62]),
    _Shape(0xFF75B8A5, [86, 28, 102, 20, 102, 58, 86, 66]),
    _Shape(0xFF173D46, [87, 33, 98, 29, 98, 36, 87, 40]),
    _Shape(0xFFD6A63D, [46, 85, 106, 66, 104, 70, 46, 89]),
    _Shape(0xFF75B8A5, [51, 92, 101, 76, 99, 79, 51, 96]),
    _Shape(0xFF173D46, [87, 43, 91, 42, 91, 47, 87, 48]),
    _Shape(0xFF173D46, [94, 41, 98, 40, 98, 45, 94, 46]),
    _Shape(0xFFD6A63D, [92, 18, 94, 17, 94, 5, 92, 6]),
    _Shape(0xFFD6A63D, [85, 12, 101, 7, 101, 9, 85, 14]),
    _Shape(0xFF75B8A5, [37, 49, 39, 48, 39, 62, 37, 63]),
    _Shape(0xFF75B8A5, [43, 47, 45, 46, 45, 60, 43, 61]),
    _Shape(0xFF75B8A5, [49, 44, 51, 43, 51, 57, 49, 58]),
    _Shape(0xFFF0C96A, [65, 40, 67, 39, 67, 54, 65, 55]),
    _Shape(0xFFF0C96A, [71, 38, 73, 37, 73, 52, 71, 53]),
    _Shape(0xFFF0C96A, [77, 36, 79, 35, 79, 50, 77, 51]),
  ],
  ShehnatArt.container: [
    _Shape(0xFF75B8A5, [17, 33, 82, 15, 100, 24, 35, 42]),
    _Shape(0xFF328D80, [17, 33, 35, 42, 35, 88, 17, 79]),
    _Shape(0xFF176D62, [35, 42, 100, 24, 100, 70, 35, 88]),
    _Shape(0xFF75B8A5, [40, 43, 42, 42, 42, 78, 40, 79]),
    _Shape(0xFF75B8A5, [48, 41.52, 50, 40.52, 50, 76.52, 48, 77.52]),
    _Shape(0xFF75B8A5, [56, 40.04, 58, 39.04, 58, 75.04, 56, 76.04]),
    _Shape(0xFF75B8A5, [64, 38.56, 66, 37.56, 66, 73.56, 64, 74.56]),
    _Shape(0xFF75B8A5, [72, 37.08, 74, 36.08, 74, 72.08, 72, 73.08]),
    _Shape(0xFF75B8A5, [80, 35.6, 82, 34.6, 82, 70.6, 80, 71.6]),
    _Shape(0xFFD6A63D, [17, 78, 35, 87, 100, 69, 100, 75, 35, 94, 17, 85]),
    _Shape(0xFFF0C96A, [17, 33, 35, 42, 35, 47, 17, 38]),
  ],
  ShehnatArt.portfolio: [
    _Shape(0xFFE3CA90, [20, 80, 88, 63, 105, 71.5, 37, 88.5]),
    _Shape(0xFF75B8A5, [20, 80, 37, 88.5, 37, 98.5, 20, 90]),
    _Shape(0xFF8FBCAA, [37, 88.5, 105, 71.5, 105, 81.5, 37, 98.5]),
    _Shape(0xFF75B8A5, [25, 51, 40, 43, 48, 47, 33, 55]),
    _Shape(0xFF328D80, [25, 51, 33, 55, 33, 84, 25, 80]),
    _Shape(0xFF176D62, [33, 55, 48, 47, 48, 76, 33, 84]),
    _Shape(0xFF75B8A5, [47, 35, 62, 27, 70, 31, 55, 39]),
    _Shape(0xFF328D80, [47, 35, 55, 39, 55, 78, 47, 74]),
    _Shape(0xFF176D62, [55, 39, 70, 31, 70, 70, 55, 78]),
    _Shape(0xFFF0C96A, [69, 17, 84, 9, 92, 13, 77, 21]),
    _Shape(0xFFD6A63D, [69, 17, 77, 21, 77, 70, 69, 66]),
    _Shape(0xFF9D6825, [77, 21, 92, 13, 92, 62, 77, 70]),
  ],
  ShehnatArt.investments: [
    _Shape(0xFF9D6825, [29, 94, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [14, 88, 44, 88, 44, 94, 14, 94]),
    _Shape(0xFFF0C96A, [29, 88, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [29, 83, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [14, 77, 44, 77, 44, 83, 14, 83]),
    _Shape(0xFFF0C96A, [29, 77, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [60, 92, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [45, 86, 75, 86, 75, 92, 45, 92]),
    _Shape(0xFFF0C96A, [60, 86, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [60, 81, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [45, 75, 75, 75, 75, 81, 45, 81]),
    _Shape(0xFFF0C96A, [60, 75, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [60, 70, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [45, 64, 75, 64, 75, 70, 45, 70]),
    _Shape(0xFFF0C96A, [60, 64, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [60, 59, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [45, 53, 75, 53, 75, 59, 45, 59]),
    _Shape(0xFFF0C96A, [60, 53, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [91, 90, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [76, 84, 106, 84, 106, 90, 76, 90]),
    _Shape(0xFFF0C96A, [91, 84, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [91, 79, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [76, 73, 106, 73, 106, 79, 76, 79]),
    _Shape(0xFFF0C96A, [91, 73, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [91, 68, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [76, 62, 106, 62, 106, 68, 76, 68]),
    _Shape(0xFFF0C96A, [91, 62, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [91, 57, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [76, 51, 106, 51, 106, 57, 76, 57]),
    _Shape(0xFFF0C96A, [91, 51, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [91, 46, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [76, 40, 106, 40, 106, 46, 76, 46]),
    _Shape(0xFFF0C96A, [91, 40, 15, 7], ellipse: true),
    _Shape(0xFF9D6825, [91, 35, 15, 7], ellipse: true),
    _Shape(0xFFD6A63D, [76, 29, 106, 29, 106, 35, 76, 35]),
    _Shape(0xFFF0C96A, [91, 29, 15, 7], ellipse: true),
    _Shape(0xFF176D62, [14, 50, 40, 33, 49, 39, 68, 21, 62, 17, 84, 12, 81, 34, 76, 29, 51, 52, 42, 46, 20, 61]),
  ],
  ShehnatArt.wallet: [
    _Shape(0xFF75B8A5, [16, 42, 86, 24, 104, 33, 34, 51]),
    _Shape(0xFF328D80, [16, 42, 34, 51, 34, 96, 16, 87]),
    _Shape(0xFF176D62, [34, 51, 104, 33, 104, 78, 34, 96]),
    _Shape(0xFF9D6825, [31, 31, 72, 16, 89, 24, 89, 44, 31, 61]),
    _Shape(0xFFF0C96A, [31, 27, 72, 12, 89, 20, 89, 35, 31, 53]),
    _Shape(0xFF176D62, [16, 42, 34, 51, 104, 33, 104, 76, 34, 96, 16, 87]),
    _Shape(0xFF328D80, [16, 42, 34, 51, 34, 96, 16, 87]),
    _Shape(0xFF173D46, [78, 59, 111, 49, 111, 70, 78, 81]),
    _Shape(0xFFD6A63D, [87, 66, 5, 5], ellipse: true),
  ],
  ShehnatArt.profile: [
    _Shape(0xFF173D46, [60, 99, 31, 12], ellipse: true),
    _Shape(0xFF328D80, [60, 88, 31, 20], ellipse: true),
    _Shape(0xFF176D62, [60, 90, 31, 17], ellipse: true),
    _Shape(0xFF9D6825, [60, 55, 17, 20], ellipse: true),
    _Shape(0xFFF0C96A, [57, 51, 17, 20], ellipse: true),
    _Shape(0xFF176D62, [57, 35, 19, 12], ellipse: true),
    _Shape(0xFF328D80, [38, 35, 76, 35, 72, 44, 41, 44]),
  ],
  ShehnatArt.addFunds: [
    _Shape(0xFF9D6825, [43, 85, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [27, 81, 59, 81, 59, 85, 27, 85]),
    _Shape(0xFFD6A63D, [43, 81, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [43, 81, 11, 5], ellipse: true),
    _Shape(0xFF9D6825, [43, 77, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [27, 73, 59, 73, 59, 77, 27, 77]),
    _Shape(0xFFD6A63D, [43, 73, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [43, 73, 11, 5], ellipse: true),
    _Shape(0xFF9D6825, [43, 69, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [27, 65, 59, 65, 59, 69, 27, 69]),
    _Shape(0xFFD6A63D, [43, 65, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [43, 65, 11, 5], ellipse: true),
    _Shape(0xFF9D6825, [43, 61, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [27, 57, 59, 57, 59, 61, 27, 61]),
    _Shape(0xFFD6A63D, [43, 57, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [43, 57, 11, 5], ellipse: true),
    _Shape(0xFF9D6825, [69, 53, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [53, 49, 85, 49, 85, 53, 53, 53]),
    _Shape(0xFFD6A63D, [69, 49, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [69, 49, 11, 5], ellipse: true),
    _Shape(0xFF9D6825, [69, 45, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [53, 41, 85, 41, 85, 45, 53, 45]),
    _Shape(0xFFD6A63D, [69, 41, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [69, 41, 11, 5], ellipse: true),
    _Shape(0xFF9D6825, [69, 37, 16, 8], ellipse: true),
    _Shape(0xFF9D6825, [53, 33, 85, 33, 85, 37, 53, 37]),
    _Shape(0xFFD6A63D, [69, 33, 16, 8], ellipse: true),
    _Shape(0xFFF0C96A, [69, 33, 11, 5], ellipse: true),
    _Shape(0xFF173D46, [84, 83, 21, 21], ellipse: true),
    _Shape(0xFF328D80, [81, 79, 21, 21], ellipse: true),
    _Shape(0xFFD1E5C8, [78, 65, 84, 65, 84, 76, 95, 76, 95, 82, 84, 82, 84, 93, 78, 93, 78, 82, 67, 82, 67, 76, 78, 76]),
  ],
  ShehnatArt.withdraw: [
    _Shape(0xFFD1E5C8, [22, 30, 89, 17, 102, 23.5, 35, 36.5]),
    _Shape(0xFF8FBCAA, [22, 30, 35, 36.5, 35, 90.5, 22, 84]),
    _Shape(0xFF75B8A5, [35, 36.5, 102, 23.5, 102, 77.5, 35, 90.5]),
    _Shape(0xFF173D46, [42, 55, 93, 43, 93, 54, 42, 68]),
    _Shape(0xFF328D80, [42, 67, 93, 54, 107, 76, 55, 92]),
    _Shape(0xFF75B8A5, [48, 70, 90, 59, 100, 73, 57, 85]),
    _Shape(0xFFE3CA90, [73, 72, 10, 5], ellipse: true),
    _Shape(0xFF176D62, [56, 43, 56, 31, 49, 33, 63, 18, 77, 25, 70, 27, 70, 39]),
  ],
  ShehnatArt.verification: [
    _Shape(0xFF173D46, [58, 12, 98, 25, 98, 66, 88, 85, 65, 106, 55, 97, 90, 64, 90, 28]),
    _Shape(0xFF328D80, [51, 15, 91, 28, 91, 65, 80, 84, 51, 105, 22, 84, 11, 65, 11, 28]),
    _Shape(0xFF176D62, [51, 24, 82, 35, 82, 63, 73, 77, 51, 94, 29, 77, 20, 63, 20, 35]),
    _Shape(0xFF9D6825, [53, 58, 22, 22], ellipse: true),
    _Shape(0xFFD6A63D, [50, 55, 22, 22], ellipse: true),
    _Shape(0xFF173D46, [36, 53, 42, 47, 49, 55, 63, 39, 69, 45, 49, 68]),
  ],
  ShehnatArt.documents: [
    _Shape(0xFF8FBCAA, [23, 28, 81, 15, 94, 21.5, 36, 34.5]),
    _Shape(0xFF75B8A5, [23, 28, 36, 34.5, 36, 99.5, 23, 93]),
    _Shape(0xFF176D62, [36, 34.5, 94, 21.5, 94, 86.5, 36, 99.5]),
    _Shape(0xFFE3CA90, [38, 34, 95, 22, 95, 83, 38, 98]),
    _Shape(0xFFD6A63D, [79, 25, 95, 22, 95, 38, 79, 41]),
    _Shape(0xFF328D80, [46, 53, 83, 45, 83, 49, 46, 57]),
    _Shape(0xFF328D80, [46, 64, 83, 56, 83, 60, 46, 68]),
    _Shape(0xFF328D80, [46, 75, 83, 67, 83, 71, 46, 79]),
  ],
  ShehnatArt.bank: [
    _Shape(0xFF75B8A5, [15, 43, 59, 14, 105, 37, 62, 60]),
    _Shape(0xFF173D46, [15, 43, 62, 60, 105, 37, 105, 46, 62, 69, 15, 52]),
    _Shape(0xFFE3CA90, [23, 58, 34, 53, 39, 55.5, 28, 60.5]),
    _Shape(0xFF8FBCAA, [23, 58, 28, 60.5, 28, 89.5, 23, 87]),
    _Shape(0xFF328D80, [28, 60.5, 39, 55.5, 39, 84.5, 28, 89.5]),
    _Shape(0xFFE3CA90, [46, 53, 57, 48, 62, 50.5, 51, 55.5]),
    _Shape(0xFF8FBCAA, [46, 53, 51, 55.5, 51, 84.5, 46, 82]),
    _Shape(0xFF328D80, [51, 55.5, 62, 50.5, 62, 79.5, 51, 84.5]),
    _Shape(0xFFE3CA90, [69, 48, 80, 43, 85, 45.5, 74, 50.5]),
    _Shape(0xFF8FBCAA, [69, 48, 74, 50.5, 74, 79.5, 69, 77]),
    _Shape(0xFF328D80, [74, 50.5, 85, 45.5, 85, 74.5, 74, 79.5]),
    _Shape(0xFF75B8A5, [15, 88, 92, 77, 103, 82.5, 26, 93.5]),
    _Shape(0xFF328D80, [15, 88, 26, 93.5, 26, 101.5, 15, 96]),
    _Shape(0xFF176D62, [26, 93.5, 103, 82.5, 103, 90.5, 26, 101.5]),
  ],
  ShehnatArt.notification: [
    _Shape(0xFF9D6825, [60, 92, 10, 7], ellipse: true),
    _Shape(0xFFD6A63D, [58, 89, 10, 7], ellipse: true),
    _Shape(0xFF173D46, [29, 76, 90, 76, 99, 87, 21, 87]),
    _Shape(0xFF176D62, [29, 76, 34, 68, 34, 46, 41, 30, 59, 22, 77, 30, 85, 46, 85, 68, 90, 76]),
    _Shape(0xFF328D80, [34, 68, 34, 46, 41, 30, 59, 22, 54, 36, 48, 49, 48, 76]),
    _Shape(0xFFD6A63D, [59, 22, 6, 6], ellipse: true),
  ],
};
