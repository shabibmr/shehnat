import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';


import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        WatchContext;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'data.dart'
    show
        ShipmentCollection,
        ListingQuantities,
        ListingProgress,
        ShipmentProgress;

// Shareable widgets each live in a separately named part file.
part 'widget_parts/detail_read_lease.dart';
part 'widget_parts/shareholder_terms.dart';
part 'widget_parts/journey_page_part.dart';
part 'widget_parts/shipment_quantities_panel.dart';
part 'widget_parts/quantity_lines.dart';
part 'widget_parts/shipment_collection_view.dart';

String formatCents(String cents) => usdAmountFromCents(cents);

const sectionGap = SizedBox(height: 12);

String holdingLocation(String id, {String? versionId}) => Uri(
  pathSegments: ['', 'portfolio', id],
  queryParameters: versionId == null ? null : {'versionId': versionId},
).toString();


class _DetailReadLease extends StatefulWidget {
  const _DetailReadLease({
    super.key,
    required this.scope,
    required this.id,
    required this.child,
  });
  final FinancialScope scope;
  final String id;
  final Widget child;
  @override
  State<_DetailReadLease> createState() => _DetailReadLeaseState();
}

class _DetailReadLeaseState extends State<_DetailReadLease> {
  @override
  void initState() {
    super.initState();
    widget.scope.retainListing(widget.id);
  }

  @override
  void dispose() {
    widget.scope.releaseListing(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String _bpsPercent(int bps) =>
    '${bps ~/ 100}.${(bps % 100).toString().padLeft(2, '0')}%';


bool _isWrittenOff(ShipmentProgress shipment) =>
    shipment.collection?.status == 'written_off';

/// Stage 5 is also how a write-off is recorded, so it is not always a sale.
String shipmentStageName(
  InvestorStrings copy,
  ShipmentProgress shipment,
  int stage,
) => stage == 5 && _isWrittenOff(shipment)
    ? copy.writtenOff
    : copy.homeStage(stage);

String listingStageName(InvestorStrings copy, ListingProgress progress) {
  if (progress.stage != 5 || !progress.shipments.any(_isWrittenOff)) {
    return copy.homeStage(progress.stage);
  }
  return progress.shipments.every(_isWrittenOff)
      ? copy.writtenOff
      : copy.partlyWrittenOff;
}
