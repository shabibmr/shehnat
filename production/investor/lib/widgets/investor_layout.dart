import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';

enum InvestorPageLayout {
  legacy(720), authentication(480), form(640), detailedForm(800),
  detail(1000), dashboard(1440), report(1440);

  const InvestorPageLayout(this.maximumWidth);
  final double maximumWidth;
}

/// Shared responsive scroll frame. Stable child slot preserves form state.
class InvestorContent extends StatelessWidget {
  const InvestorContent({
    super.key,
    required this.child,
    this.storageKey,
    this.maxWidth,
    this.topPadding,
    this.layout = InvestorPageLayout.legacy,
  });

  final Widget child;
  final Key? storageKey;
  final double? maxWidth;
  final double? topPadding;
  final InvestorPageLayout layout;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, box) {
        final gutter = box.maxWidth >= 840
            ? ShehnatSpace.space4
            : ShehnatSpace.space2;
        return ListView(
          key: storageKey,
          padding: EdgeInsets.fromLTRB(
            gutter,
            topPadding ?? gutter,
            gutter,
            gutter,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                key: const ValueKey('investor-content-frame'),
                constraints: BoxConstraints(maxWidth: maxWidth ?? layout.maximumWidth),
                child: SizedBox(width: double.infinity, child: child),
              ),
            ),
          ],
        );
      },
    ),
  );
}
