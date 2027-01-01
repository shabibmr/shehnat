part of '../shell.dart';

/// Keeps the navigation subtree in a stable slot when the viewport changes.
/// A rail on wide screens frees vertical space; compact screens retain tabs.
class AdaptiveInvestorShell extends StatelessWidget {
  const AdaptiveInvestorShell({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.labels,
    required this.body,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<String> labels;
  final Widget body;
  static const _art = [
    ShehnatArt.home,
    ShehnatArt.shipment,
    ShehnatArt.investments,
    ShehnatArt.wallet,
    ShehnatArt.profile,
  ];

  /// Bottom destinations divide the SafeArea width equally. Measure the
  /// localized labels at the user's actual text scale, using both Material
  /// label styles, instead of assuming one width breakpoint fits every font.
  bool _compactLabelsFit(BuildContext context, double width) {
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final navigationTheme = NavigationBarTheme.of(context);
    final direction = Directionality.of(context);
    final padding =
        (navigationTheme.labelPadding ?? const EdgeInsets.only(top: 4)).resolve(
          direction,
        );
    final available =
        (width - media.padding.horizontal) / labels.length - padding.horizontal;
    return _widestLabel(context, [
          for (final states in <Set<WidgetState>>[
            const <WidgetState>{},
            const <WidgetState>{WidgetState.selected},
          ])
            navigationTheme.labelTextStyle?.resolve(states) ??
                theme.textTheme.labelMedium,
        ]) <=
        available;
  }

  /// Width of the longest label on one line at the user's text scale.
  double _widestLabel(BuildContext context, List<TextStyle?> styles) {
    var widest = 0.0;
    for (final label in labels) {
      for (final style in styles) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
          maxLines: 1,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
    }
    return widest;
  }

  /// The side menu grows past its usual width rather than break a label. The
  /// extended menu also holds an 80 wide icon column beside each label.
  double _railWidth(BuildContext context, {required bool extended}) {
    final rail = NavigationRailTheme.of(context);
    final text = Theme.of(context).textTheme;
    final label = _widestLabel(context, [
      rail.selectedLabelTextStyle ?? text.labelMedium,
      rail.unselectedLabelTextStyle ?? text.labelMedium,
      text.bodyMedium,
    ]);
    final needed = (label + (extended ? 96 : 16)).ceilToDouble();
    final usual = extended ? 200.0 : 104.0;
    return (needed > usual ? needed : usual) +
        MediaQuery.paddingOf(context).horizontal;
  }

  KeyEventResult _selectWithKeyboard(KeyEvent event, {required bool rail, required bool rtl}) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final int next;
    if (key == LogicalKeyboardKey.home) {
      next = 0;
    } else if (key == LogicalKeyboardKey.end) {
      next = labels.length - 1;
    } else if (rail && key == LogicalKeyboardKey.arrowDown) {
      next = (selectedIndex + 1) % labels.length;
    } else if (rail && key == LogicalKeyboardKey.arrowUp) {
      next = (selectedIndex - 1 + labels.length) % labels.length;
    } else if (!rail && key == LogicalKeyboardKey.arrowRight) {
      next = (selectedIndex + (rtl ? -1 : 1)) % labels.length;
    } else if (!rail && key == LogicalKeyboardKey.arrowLeft) {
      next = (selectedIndex + (rtl ? 1 : -1)) % labels.length;
    } else {
      return KeyEventResult.ignored;
    }
    if (next != selectedIndex) onSelected(next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 840 && constraints.maxHeight >= 480;
      final largeText = MediaQuery.textScalerOf(context).scale(14) >= 25;
      final enlargedPhone = constraints.maxWidth <= 430 &&
          MediaQuery.textScalerOf(context).scale(12) > 12.01;
      final extended = constraints.maxWidth >= 1200 && !largeText;
      final showLabels =
          !largeText && !enlargedPhone &&
          constraints.maxWidth >= 390 &&
          _compactLabelsFit(context, constraints.maxWidth);
      final tokens = ShehnatTokens.of(context);
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: wide ? _railWidth(context, extended: extended) : 0,
              child: wide
                  ? Semantics(
                      container: true,
                      label: InvestorStrings.of(context).navigation,
                      child: Focus(
                        key: const Key('investor-rail-keyboard'),
                        onKeyEvent: (_, event) => _selectWithKeyboard(
                          event, rail: true, rtl: false,
                        ),
                        child: SafeArea(
                          child: NavigationRail(
                          backgroundColor: tokens.surface,
                          indicatorColor: tokens.surfaceSubtle,
                          selectedIndex: selectedIndex,
                          onDestinationSelected: onSelected,
                          extended: extended,
                          leading: largeText
                              ? Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(
                                    labels[selectedIndex],
                                    key: const Key('rail-current-destination'),
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : null,
                          labelType: largeText || extended
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.selected,
                          scrollable: true,
                          destinations: [
                            for (var i = 0; i < labels.length; i++)
                              NavigationRailDestination(
                                icon: Tooltip(
                                  message: labels[i],
                                  child: ShehnatIllustration(_art[i], size: 28),
                                ),
                                selectedIcon: Tooltip(
                                  message: labels[i],
                                  child: ShehnatIllustration(_art[i], size: 32),
                                ),
                                label: Text(labels[i]),
                              ),
                          ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            SizedBox(
              width: wide ? 1 : 0,
              child: wide
                  ? VerticalDivider(width: 1, color: tokens.line)
                  : null,
            ),
            Expanded(child: body),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : Semantics(
                container: true,
                label: InvestorStrings.of(context).navigation,
                child: Focus(
                  key: const Key('investor-compact-keyboard'),
                  onKeyEvent: (_, event) => _selectWithKeyboard(
                    event,
                    rail: false,
                    rtl: Directionality.of(context) == TextDirection.rtl,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: tokens.line)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!showLabels)
                          SafeArea(
                            top: false,
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                labels[selectedIndex],
                                key: const Key('compact-current-destination'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        NavigationBar(
                          selectedIndex: selectedIndex,
                          onDestinationSelected: onSelected,
                          labelBehavior: showLabels
                              ? NavigationDestinationLabelBehavior.alwaysShow
                              : NavigationDestinationLabelBehavior.alwaysHide,
                          destinations: [
                            for (var i = 0; i < labels.length; i++)
                              NavigationDestination(
                                key: ValueKey('investor-destination-$i'),
                                icon: ShehnatIllustration(_art[i], size: 28),
                                selectedIcon: ShehnatIllustration(
                                  _art[i],
                                  size: 32,
                                ),
                                label: labels[i],
                                tooltip: labels[i],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
