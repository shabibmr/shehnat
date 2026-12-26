import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

const _gap = 12.0;
const _peek = 28.0;
const _minCard = 360.0;

/// A horizontal row that stops on a card and shows the edge of the next one.
/// Card heights follow their content, so nothing is clipped at large text.
class HomeCarousel extends StatefulWidget {
  const HomeCarousel({super.key, required this.children});
  final List<Widget> children;

  @override
  State<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends State<HomeCarousel> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final count = widget.children.length;
      // As many whole cards as fit, then only the edge of the next one.
      final columns = max(1, (bounds.maxWidth - _peek) ~/ (_minCard + _gap));
      final width = max(
        0.0,
        count > columns
            ? (bounds.maxWidth - _peek - _gap * columns) / columns
            : min(bounds.maxWidth, 440.0),
      );
      final t = ShehnatTokens.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            // Card shadows fall outside the row.
            clipBehavior: Clip.none,
            physics: _CardSnapPhysics(width + _gap),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: _gap,
              children: [
                for (final child in widget.children)
                  SizedBox(key: child.key, width: width, child: child),
              ],
            ),
          ),
          if (count > 1)
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: ShehnatSpace.space1),
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) {
                    var current = 0;
                    if (_controller.hasClients) {
                      final position = _controller.position;
                      // The last card cannot reach the start edge.
                      current =
                          position.pixels > 0 &&
                              position.pixels >= position.maxScrollExtent - 1
                          ? count - 1
                          : (position.pixels / (width + _gap)).round();
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 6,
                      children: [
                        for (var i = 0; i < count; i++)
                          Container(
                            width: i == current ? 18 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: i == current ? t.primary : t.line,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _CardSnapPhysics extends ScrollPhysics {
  const _CardSnapPhysics(this.extent, {super.parent});
  final double extent;

  @override
  _CardSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _CardSnapPhysics(extent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Let the parent settle an overscroll.
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    var page = position.pixels / extent;
    if (velocity < -tolerance.velocity) {
      page -= .5;
    } else if (velocity > tolerance.velocity) {
      page += .5;
    }
    final target = (page.roundToDouble() * extent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
