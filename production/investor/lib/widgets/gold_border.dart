import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Cards under this are edged in gold. Shared cards used elsewhere keep the
/// ordinary line.
class GoldBorders extends InheritedWidget {
  const GoldBorders({super.key, required super.child});

  static const side = BorderSide(color: ShehnatColors.gold);

  static BorderSide of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GoldBorders>() != null
      ? side
      : BorderSide(color: ShehnatTokens.of(context).line);

  @override
  bool updateShouldNotify(GoldBorders oldWidget) => false;
}
