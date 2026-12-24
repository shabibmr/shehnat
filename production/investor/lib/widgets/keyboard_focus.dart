import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Keyboard focus for the whole app: Tab always brings the control it lands on
/// into view, and that control has one ring that shows on any background. If the
/// control disappears, the next Tab carries on from where it was. On the web,
/// Tab past the last control goes back to the browser.
class KeyboardFocusFrame extends StatefulWidget {
  const KeyboardFocusFrame({super.key, required this.child});

  final Widget child;

  /// Tests run off the web, so they switch the browser behaviour on here.
  @visibleForTesting
  static bool? debugLeaveAtEdge;

  @override
  State<KeyboardFocusFrame> createState() => _KeyboardFocusFrameState();
}

class _KeyboardFocusFrameState extends State<KeyboardFocusFrame> {
  final _paintKey = GlobalKey();
  late final _policy = _ResumingPolicy(_resume);
  ({FocusNode node, FocusScopeNode scope, Rect rect})? _held;
  ({FocusScopeNode scope, Rect rect})? _lost;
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

  void _focusChanged() {
    WidgetsBinding.instance.ensureVisualUpdate();
    final node = FocusManager.instance.primaryFocus;
    final held = _held;
    // The focused control went away but its page is still there. Flutter would
    // jump to whatever had focus before it, usually at the top. Focus nothing
    // instead (so Enter cannot press something unasked) and remember the place.
    if (held != null &&
        !identical(node, held.node) &&
        !_attached(held.node) &&
        _attached(held.scope)) {
      _held = null;
      _lost = (scope: held.scope, rect: held.rect);
      node?.unfocus();
    } else if (node != null && node is! FocusScopeNode) {
      _lost = null;
    }
    if (KeyboardFocusFrame.debugLeaveAtEdge ?? kIsWeb) _openEdge(node);
  }

  void _highlightChanged(FocusHighlightMode _) => _focusChanged();

  static bool _attached(FocusNode node) =>
      node.parent != null && (node.context?.mounted ?? false);

  /// Lets Tab out of the app from the page route. Dialogs keep focus inside.
  void _openEdge(FocusNode? node) {
    final scopes = [
      for (var n = node; n != null; n = n.parent)
        if (n is FocusScopeNode) n,
    ];
    // Outermost last: root focus scope, view scope, navigator, its page.
    if (scopes.length < 4) return;
    final page = scopes[scopes.length - 4];
    final context = page.context;
    if (context != null && ModalRoute.of(context) is PageRoute) {
      page.traversalEdgeBehavior = TraversalEdgeBehavior.leaveFlutterView;
      scopes[scopes.length - 3].traversalEdgeBehavior =
          TraversalEdgeBehavior.leaveFlutterView;
    }
  }

  /// Moves on from the place of a control that disappeared.
  bool _resume(FocusNode current, {required bool forward}) {
    final lost = _lost;
    if (lost == null || !identical(current, lost.scope)) return false;
    _lost = null;
    bool after(Rect r) =>
        r.top > lost.rect.top + 1 ||
        (r.top > lost.rect.top - 1 && r.left >= lost.rect.left - 1);
    final nodes = [
      for (final node in lost.scope.traversalDescendants)
        if (node is! FocusScopeNode &&
            node.canRequestFocus &&
            !node.skipTraversal &&
            node.context != null &&
            after(node.rect) == forward)
          node,
    ]..sort((a, b) {
      final rows = a.rect.top.compareTo(b.rect.top);
      return rows != 0 ? rows : a.rect.left.compareTo(b.rect.left);
    });
    if (nodes.isEmpty) return false;
    _focus(forward ? nodes.first : nodes.last);
    return true;
  }

  /// Runs after every frame, without asking for one, so the ring follows its
  /// control through scrolling and animation.
  void _track(Duration _) {
    if (!mounted) return;
    _target.value = _measure();
    final node = FocusManager.instance.primaryFocus;
    final scope = node?.enclosingScope;
    if (node != null &&
        node is! FocusScopeNode &&
        scope != null &&
        _attached(node) &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      _held = (node: node, scope: scope, rect: node.rect);
    }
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

class _ResumingPolicy extends ReadingOrderTraversalPolicy {
  _ResumingPolicy(this.resume)
    : super(requestFocusCallback: _KeyboardFocusFrameState._focus);

  final bool Function(FocusNode, {required bool forward}) resume;

  final _refusals = ValueNotifier(0);

  @override
  bool next(FocusNode currentNode) =>
      resume(currentNode, forward: true) ||
      _move(() => super.next(currentNode));

  @override
  bool previous(FocusNode currentNode) =>
      resume(currentNode, forward: false) ||
      _move(() => super.previous(currentNode));

  /// From a page inside the menu, Flutter asks the surrounding one to move on
  /// and claims the key even if that one let go. Pass its refusal back instead.
  bool _move(bool Function() move) {
    final before = _refusals.value;
    final moved = move();
    if (!moved) _refusals.value++;
    return moved && _refusals.value == before;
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
