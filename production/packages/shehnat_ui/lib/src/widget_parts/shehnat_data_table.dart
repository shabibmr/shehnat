part of '../components.dart';

class ShehnatDataTable extends StatelessWidget {
  const ShehnatDataTable({
    super.key,
    required this.caption,
    required this.columns,
    required this.rows,
  });
  final String caption;
  final List<DataColumn> columns;
  final List<DataRow> rows;
  @override
  Widget build(BuildContext c) => Semantics(
    label: caption,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStatePropertyAll(
          ShehnatTokens.of(c).surfaceSubtle,
        ),
        dataRowMinHeight: 56,
        dataRowMaxHeight: 120,
        columns: columns,
        rows: rows,
      ),
    ),
  );
}
