import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'restored_ui_matrix_fixture.dart';

void main() {
  // Pairwise coverage complements the existing 100-case primary-theme route
  // sweep. Each case traverses all 18 authenticated routes and their scroll
  // extents, with viewport-level accessibility checks at both ends.
  const cases = [
    (Size(320, 640), false, TextDirection.rtl, 2.0),
    (Size(390, 844), true, TextDirection.ltr, 1.0),
    (Size(768, 1024), true, TextDirection.rtl, 2.0),
    (Size(1024, 768), false, TextDirection.rtl, 1.0),
    (Size(1440, 900), true, TextDirection.ltr, 2.0),
    (Size(1440, 900), true, TextDirection.rtl, 1.0),
    // A phone held sideways: too short for pinned actions on Details.
    (Size(640, 320), false, TextDirection.ltr, 1.0),
    (Size(640, 320), false, TextDirection.ltr, 2.0),
    (Size(844, 390), true, TextDirection.ltr, 2.0),
  ];
  for (final (size, mint, direction, scale) in cases) {
    testWidgets('restored route matrix $size mint=$mint $direction text x$scale',
      (tester) => exerciseRestoredRoutes(tester, size: size, mint: mint,
        direction: direction, scale: scale));
  }
}
