import 'package:material_ui/material_ui.dart';

enum InvestorMotionEffect { entrance, confirmation }

/// Finite decorative motion. Never wrap financial values, controls or
/// disclosures. Confirmation is only for a validated outcome, not pending
/// requests, or an isolated synthetic gallery preview.
class InvestorDecorativeMotion extends StatelessWidget {
  const InvestorDecorativeMotion({
    super.key,
    required this.child,
    this.enabled = true,
    this.effect = InvestorMotionEffect.entrance,
  });

  final Widget child;
  final bool enabled;
  final InvestorMotionEffect effect;

  @override
  Widget build(BuildContext context) {
    if (!enabled ||
        MediaQuery.of(context).disableAnimations ||
        !TickerMode.valuesOf(context).enabled) {
      return child;
    }
    final confirmation = effect == InvestorMotionEffect.confirmation;
    return TweenAnimationBuilder<double>(
      key: ValueKey(
        confirmation ? 'decorative-confirmation' : 'decorative-entrance',
      ),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: confirmation ? 240 : 220),
      curve: Curves.easeOut,
      child: child,
      builder: (context, progress, child) => confirmation
          ? Transform.scale(scale: 0.96 + 0.04 * progress, child: child)
          : Transform.translate(
              offset: Offset(0, 8 * (1 - progress)),
              child: child,
            ),
    );
  }
}
