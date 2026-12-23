import 'package:material_ui/material_ui.dart';

/// One short, non-looping decorative entrance. Never wrap financial values,
/// controls or disclosures. Device reduced-motion settings override the effect.
class InvestorDecorativeMotion extends StatelessWidget {
  const InvestorDecorativeMotion({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || MediaQuery.of(context).disableAnimations) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      key: const ValueKey('decorative-entrance'),
      tween: Tween(begin: 8, end: 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: child,
      builder: (context, offset, child) => Transform.translate(
        offset: Offset(0, offset),
        child: child,
      ),
    );
  }
}
