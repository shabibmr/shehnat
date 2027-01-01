part of '../shared.dart';

/// Two-column bordered KPI tile grid; collapses to one column when narrow
/// or under enlarged text scales, with equal-height rows.
class DetailKpiGrid extends StatelessWidget {
  const DetailKpiGrid({super.key, required this.tiles});

  final List<DetailKpiTile> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final columns =
            bounds.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(16) > 22
            ? 1
            : 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            for (var i = 0; i < tiles.length; i += columns)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    for (final tile in tiles.skip(i).take(columns))
                      Expanded(child: tile),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
