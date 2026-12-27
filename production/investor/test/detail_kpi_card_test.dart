import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/shared.dart';

void main() {
  testWidgets(
    'DetailKpiTile aligns label top-left and value bottom-right in equal-height rows',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: investorTheme(),
          home: const Scaffold(
            body: SizedBox(
              width: 360,
              child: DetailKpiGrid(
                tiles: [
                  DetailKpiTile('Short', r'$100'),
                  DetailKpiTile(
                    'A much longer label that wraps onto multiple lines',
                    r'$2,500',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final tiles = tester.widgetList<DetailKpiTile>(
        find.byType(DetailKpiTile),
      );
      expect(tiles.length, 2);

      final box0 = tester.getRect(find.byType(DetailKpiTile).at(0));
      final box1 = tester.getRect(find.byType(DetailKpiTile).at(1));
      expect(box0.height, closeTo(box1.height, 0.01));

      final label0 = tester.getRect(find.text('Short'));
      final value0 = tester.getRect(find.text(r'$100'));
      expect(label0.left, lessThan(value0.left));
      expect(label0.top, lessThan(value0.top));
      expect(value0.right, closeTo(box0.right - 12, 0.5));
      expect(value0.bottom, closeTo(box0.bottom - 12, 0.5));
    },
  );
}
