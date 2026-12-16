import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Shared responsive scroll frame. Stable child slot preserves form state.
class InvestorContent extends StatelessWidget {
  const InvestorContent({
    super.key,
    required this.child,
    this.storageKey,
    this.maxWidth = 720,
  });

  final Widget child;
  final Key? storageKey;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, box) {
        final gutter = box.maxWidth >= 840
            ? ShehnatSpace.space4
            : ShehnatSpace.space2;
        return ListView(
          key: storageKey,
          padding: EdgeInsets.all(gutter),
          children: [
            Center(
              child: ConstrainedBox(
                key: const ValueKey('investor-content-frame'),
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: SizedBox(width: double.infinity, child: child),
              ),
            ),
          ],
        );
      },
    ),
  );
}
