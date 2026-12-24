import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Keyboard focus for the whole app: Tab always brings the control it lands on
/// into view, and that control has one ring that shows on any background.
class KeyboardFocusFrame extends StatefulWidget {
  const KeyboardFocusFrame({super.key, required this.child});

  final Widget child;

  @override
  State<KeyboardFocusFrame> createState() => _KeyboardFocusFrameState();
}

class _KeyboardFocusFrameState extends State<KeyboardFocusFrame> {
  final _paintKey = GlobalKey();
  final _policy = ReadingOrderTraversalPolicy(requestFocusCallback: _focus);
  final _target = ValueNotifier<_Target?>(null);

  /// Flutter scrolls only in the direction of travel, so focus that wraps from
  /// the last control to the first would stay off screen. Reveal it both ways.
  static void _focus(
    FocusNode node, {
    ScrollPositionAlignmentPolicy? alignmentPolicy,
    double? alignment,
    Duration? duration,
    Curve? curve,
  }) {
    node.requestFocus();
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      unawaited(
        Scrollable.ensureVisible(node.context!, alignmentPolicy: policy),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
    FocusManager.instance.addHighlightModeListener(_highlightChanged);
    WidgetsBinding.instance.addPostFrameCallback(_track);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    FocusManager.instance.removeHighlightModeListener(_highlightChanged);
    _target.dispose();
    super.dispose();
  }

  void _focusChanged() => WidgetsBinding.instance.ensureVisualUpdate();
  void _highlightChanged(FocusHighlightMode _) => _focusChanged();

  /// Runs after every frame, without asking for one, so the ring follows its
  /// control through scrolling and animation.
  void _track(Duration _) {
    if (!mounted) return;
    _target.value = _measure();
    WidgetsBinding.instance.addPostFrameCallback(_track);
  }

  _Target? _measure() {
    final node = FocusManager.instance.primaryFocus;
    final context = node?.context;
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional ||
        node is FocusScopeNode ||
        context == null ||
        !context.mounted ||
        node!.skipTraversal ||
        // Text fields already show focus with their own border.
        context.findAncestorWidgetOfExactType<EditableText>() != null) {
      return null;
    }
    final frame = _paintKey.currentContext?.findRenderObject();
    final control = context.findRenderObject();
    if (frame is! RenderBox || control == null || !control.attached) return null;

    final rect = MatrixUtils.transformRect(
      control.getTransformTo(frame),
      control.semanticBounds,
    );
    var visible = Offset.zero & frame.size;
    RenderObject child = control;
    while (child != frame) {
      final parent = child.parent;
      if (parent == null) return null; // Focus is outside this app.
      final clip = parent.describeApproximatePaintClip(child);
      if (clip != null) {
        visible = visible.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(frame), clip),
        );
      }
      child = parent;
    }
    return visible.overlaps(rect) ? (rect: rect, visible: visible) : null;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ShehnatTokens.of(context);
    return FocusTraversalGroup(
      policy: _policy,
      child: CustomPaint(
        key: _paintKey,
        foregroundPainter: _RingPainter(
          _target,
          inner: tokens.surface,
          outer: tokens.focusRing,
        ),
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

typedef _Target = ({Rect rect, Rect visible});

/// Two rings side by side: whichever matches the background, the other shows.
class _RingPainter extends CustomPainter {
  _RingPainter(this.target, {required this.inner, required this.outer})
    : super(repaint: target);

  final ValueNotifier<_Target?> target;
  final Color inner;
  final Color outer;

  static const _line = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final target = this.target.value;
    if (target == null) return;
    canvas.clipRect(target.visible.inflate(_line * 2));
    // Controls at the edge of the window keep all four sides.
    final ring = target.rect
        .inflate(_line * 2)
        .intersect(Offset.zero & size);
    for (final (color, inset) in [(inner, _line * 1.5), (outer, _line / 2)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          ring.deflate(inset),
          const Radius.circular(ShehnatRadius.control),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _line
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.target != target || old.inner != inner || old.outer != outer;
}
