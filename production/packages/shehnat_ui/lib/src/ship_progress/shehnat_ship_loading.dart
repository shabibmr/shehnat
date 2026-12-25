import 'package:material_ui/material_ui.dart';

import 'shehnat_ship_progress_indicator.dart';

/// Inline loading-to-content transition driven by the caller's real state.
/// The content stays mounted; while loading, it is unfocusable, inaccessible
/// and noninteractive. This is not a global overlay or a financial command
/// lock. Never use it to replace authoritative success/error handling.
class ShehnatShipLoading extends StatelessWidget {
  const ShehnatShipLoading({
    super.key,
    required this.loading,
    required this.label,
    required this.child,
    this.animate = true,
  });

  final bool loading;
  final String label;
  final Widget child;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final still = !animate || MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : const Duration(milliseconds: 180);
    return AnimatedCrossFade(
      firstChild: ExcludeSemantics(
        excluding: loading,
        child: ExcludeFocus(
          excluding: loading,
          child: IgnorePointer(ignoring: loading, child: child),
        ),
      ),
      secondChild: ExcludeSemantics(
        excluding: !loading,
        child: TickerMode(
          enabled: loading,
          child: ShehnatShipProgressIndicator.indeterminate(
            label: label,
            animate: !still,
          ),
        ),
      ),
      crossFadeState: loading
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      duration: duration,
      sizeCurve: Curves.easeOut,
      firstCurve: Curves.easeOut,
      secondCurve: Curves.easeOut,
    );
  }
}
