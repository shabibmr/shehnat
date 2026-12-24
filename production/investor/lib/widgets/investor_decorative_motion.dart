import 'package:material_ui/material_ui.dart';

enum InvestorMotionEffect { entrance, confirmation }

/// Finite decorative motion. Never wrap financial values, controls or
/// disclosures. Confirmation is only for a validated outcome, not pending
/// requests, or an isolated synthetic gallery preview.
class InvestorDecorativeMotion extends StatefulWidget {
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
  State<InvestorDecorativeMotion> createState() => _InvestorDecorativeMotionState();
}

class _InvestorDecorativeMotionState extends State<InvestorDecorativeMotion>
    with WidgetsBindingObserver {
  bool _suppressed = false;

  bool get _foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  bool get _canAnimate => widget.enabled && _foreground &&
      !MediaQuery.of(context).disableAnimations && TickerMode.valuesOf(context).enabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_canAnimate) _suppressed = true;
  }

  @override
  void didUpdateWidget(covariant InvestorDecorativeMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.effect != widget.effect) _suppressed = !_canAnimate;
    if (!_canAnimate) _suppressed = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_suppressed) {
      setState(() => _suppressed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Once interrupted, do not replay on focus/reduced-motion changes.
    // A genuinely new keyed artwork or explicit gallery replay is distinct.
    if (_suppressed || !_canAnimate) return widget.child;
    final confirmation = widget.effect == InvestorMotionEffect.confirmation;
    return TweenAnimationBuilder<double>(
      key: ValueKey(
        confirmation ? 'decorative-confirmation' : 'decorative-entrance',
      ),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: confirmation ? 240 : 220),
      curve: Curves.easeOut,
      child: widget.child,
      builder: (context, progress, child) => confirmation
          ? Transform.scale(scale: 0.96 + 0.04 * progress, child: child)
          : Transform.translate(
              offset: Offset(0, 8 * (1 - progress)),
              child: child,
            ),
    );
  }
}
