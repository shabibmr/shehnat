import 'package:material_ui/material_ui.dart';

/// Sorts its controls together, apart from those around it. A fixed bottom bar
/// and the page above it each need one, or Tab jumps between them.
class KeyboardFocusRegion extends StatelessWidget {
  const KeyboardFocusRegion({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy:
        FocusTraversalGroup.maybeOf(context) ?? ReadingOrderTraversalPolicy(),
    child: child,
  );
}
