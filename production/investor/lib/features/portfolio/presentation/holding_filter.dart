import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import '../domain/listing_group.dart';

class HoldingFilter extends StatefulWidget {
  const HoldingFilter({super.key, required this.portfolio, required this.tile,
    this.initialGroup = ListingGroup.ongoing, this.onSelected,
    this.noOngoingTitle});
  /// Replaces the empty message on the On-going tab. When set and nothing is
  /// on-going, the tabs are hidden and the completed list is shown.
  final String? noOngoingTitle;
  final ListingGroup initialGroup;
  final ValueChanged<ListingGroup>? onSelected;
  final PortfolioData portfolio;
  final Widget Function(Holding) tile;

  @override
  State<HoldingFilter> createState() => _HoldingFilterState();
}

class _HoldingFilterState extends State<HoldingFilter>
    with SingleTickerProviderStateMixin {
  late int _selectedIndex = widget.initialGroup.index;
  late final TabController _tabs = TabController(
    length: ListingGroup.values.length,
    initialIndex: widget.initialGroup.index,
    vsync: this,
  )..addListener(() {
      if (mounted && _tabs.index != _selectedIndex) {
        setState(() => _selectedIndex = _tabs.index);
      }
    });

  // A new address changes the tab in place, so the tab keeps keyboard focus.
  @override
  void didUpdateWidget(HoldingFilter old) {
    super.didUpdateWidget(old);
    if (old.initialGroup != widget.initialGroup) {
      _selectedIndex = widget.initialGroup.index;
      _tabs.index = widget.initialGroup.index;
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final portfolio = widget.portfolio;
    final copy = InvestorStrings.of(context);
    final summary = portfolio.summary;
    // With more pages to load, an on-going holding may still be coming.
    final noTabs = widget.noOngoingTitle != null &&
        !portfolio.hasMore &&
        !portfolio.items.any((h) => ListingGroup.ongoing.includes(h.status));
    final group = noTabs
        ? ListingGroup.completed
        : ListingGroup.values[_selectedIndex];
    final visible = portfolio.items
        .where((h) => group.includes(h.status))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!noTabs) TabBar(
          controller: _tabs,
          onTap: (index) =>
              widget.onSelected?.call(ListingGroup.values[index]),
          tabs: [
            for (final option in ListingGroup.values)
              Tab(text: copy.listingGroup(option)),
          ],
        ),
              if (portfolio.hasMore) ...[
                const SizedBox(height: ShehnatSpace.space1),
                ShehnatCallout(message: copy.partialHoldings(
                  portfolio.items.length, summary?.holdingCount)),
              ],
              if (visible.isEmpty)
                ShehnatEmptyState(
                  title: noTabs || group == ListingGroup.ongoing
                      ? widget.noOngoingTitle ?? copy.noMatchingHoldings
                      : copy.noMatchingHoldings,
                  illustration: ShehnatArt.shipment,
                ),
              if (visible.isNotEmpty) ...[
                const SizedBox(height: ShehnatSpace.space1),
                LayoutBuilder(builder: (context, box) {
                  final columns = box.maxWidth >= 860 &&
                    MediaQuery.textScalerOf(context).scale(16) <= 22 ? 2 : 1;
                  final width = (box.maxWidth - (columns - 1) * ShehnatSpace.space2) / columns;
                  return Wrap(spacing: ShehnatSpace.space2, runSpacing: ShehnatSpace.space2,
                    children: [
                      for (final holding in visible)
                        SizedBox(key: ValueKey((holding.id, holding.versionId)),
                          width: width, child: widget.tile(holding)),
                    ]);
                }),
              ],
            ],
          );
  }
}
