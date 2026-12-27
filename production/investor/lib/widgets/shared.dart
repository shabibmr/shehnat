import 'package:shehnat_investor/widgets/gold_border.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/participation/data.dart' show participationError;
import 'package:shehnat_investor/l10n/investor_strings.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/status_line.dart';
part 'widget_parts/money_text.dart';
part 'widget_parts/figure_row.dart';
part 'widget_parts/listing_row.dart';
part 'widget_parts/transaction_row.dart';
part 'widget_parts/async_body.dart';
part 'widget_parts/detail_kpi_tile.dart';
part 'widget_parts/detail_kpi_grid.dart';

enum StatusTone { neutral, success, warning, danger }


String _shown(String cents, String unavailable) {
  try {
    return usdFromCents(cents);
  } on FormatException {
    return unavailable;
  }
}


String errorText(Object error) {
  return participationError(error);
}
