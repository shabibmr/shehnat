import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

/// Keeps a small "Demo" tag above every demo screen, so practice money is never
/// read as real money. It takes its own line and never covers content.
class DemoTagged extends StatelessWidget {
  const DemoTagged({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Material(
        color: ShehnatColors.deepEmerald,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            width: double.infinity,
            child: Text(
              InvestorStrings.of(context).demoTag,
              key: const Key('demo-banner'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: ShehnatColors.ivory, fontSize: 12),
            ),
          ),
        ),
      ),
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: child,
        ),
      ),
    ],
  );
}
