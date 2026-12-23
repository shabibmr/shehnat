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

String formatCents(String cents) => usdAmountFromCents(cents);

const sectionGap = SizedBox(height: 12);

String holdingLocation(String id, {String? versionId}) => Uri(
  pathSegments: ['', 'portfolio', id],
  queryParameters: versionId == null ? null : {'versionId': versionId},
).toString();

/// A route owns its detail reads until it leaves the navigation stack.
class DetailReadLease extends StatelessWidget {
  const DetailReadLease({
    super.key,
    required this.listingId,
    required this.child,
  });
  final String listingId;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    return _DetailReadLease(
      key: ValueKey((scope, listingId)),
      scope: scope,
      id: listingId,
      child: child,
    );
  }
}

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

class ShareholderTerms extends StatelessWidget {
  const ShareholderTerms(this.terms, {super.key});
  final ShareholderDisclosure terms;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(InvestorStrings.of(context).shareholderListing),
      if (terms.depositWaived) ...[
        Text(InvestorStrings.of(context).dealBrokerDepositWaived),
        if (terms.standInCents != null)
          Text(
            InvestorStrings.of(context)
                .treasuryStandInUsd(formatCents(terms.standInCents!)),
          ),
        if (terms.standInBps != null)
          Text(
            InvestorStrings.of(context)
                .standInShareOfFunding(_bpsPercent(terms.standInBps!)),
          ),
      ],
      if (terms.shareholderShareBps != null && terms.reserveShareBps != null)
        Text(
          InvestorStrings.of(context).shareholderReserveSplit(
            _bpsPercent(terms.shareholderShareBps!),
            _bpsPercent(terms.reserveShareBps!),
          ),
        ),
    ],
  );
}

class JourneyPage extends StatelessWidget {
  const JourneyPage({
    super.key,
    required this.id,
    required this.title,
    required this.child,
    this.refresh,
    this.illustration,
    this.actions = const [],
    this.emerald = false,
  });

  /// Deep-emerald app bar for the two showcase screens.
  final bool emerald;
  final List<Widget> actions;
  final String id, title;
  final ShehnatArt? illustration;
  final Widget child;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    appBar: AppBar(
      backgroundColor: emerald ? ShehnatTokens.of(c).signatureBg : null,
      foregroundColor: emerald ? ShehnatTokens.of(c).signatureInk : null,
      iconTheme: emerald
          ? IconThemeData(color: ShehnatTokens.of(c).signatureAccent)
          : null,
      actionsIconTheme: emerald
          ? IconThemeData(color: ShehnatTokens.of(c).signatureAccent)
          : null,
      titleTextStyle: emerald
          ? Theme.of(c).textTheme.headlineSmall?.copyWith(
              color: ShehnatTokens.of(c).signatureInk,
              fontWeight: FontWeight.w700,
            )
          : null,
      shape: emerald
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(ShehnatRadius.panel),
              ),
            )
          : null,
      title: Semantics(header: true, child: Text(title)),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: InvestorStrings.of(c).refresh,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ...actions,
      ],
    ),
    body: InvestorContent(
      storageKey: ValueKey('$id:$title'),
      layout: switch (id) {
        'DASH-01' ||
        'SHP-01' ||
        'INV-01' ||
        'WAL-01' => InvestorPageLayout.dashboard,
        'SHP-03' || 'INV-03' => InvestorPageLayout.detail,
        'SHP-11' => InvestorPageLayout.detailedForm,
        _ => InvestorPageLayout.legacy,
      },
      child: illustration == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ShehnatIllustration(illustration!, size: 88),
                ),
                const SizedBox(height: ShehnatSpace.space1),
                child,
              ],
            ),
    ),
  );
}

class ShipmentQuantitiesPanel extends StatelessWidget {
  const ShipmentQuantitiesPanel({super.key, required this.listingId, this.versionId});
  final String listingId;
  final String? versionId;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return InvestorCompactPanel(
      title: copy.shipmentQuantities,
      child: InvestorReadView(
        quietForKyc: versionId != null,
        bloc: context.watch<FinancialScope>().quantities(
          listingId,
          versionId: versionId,
        ),
        builder: QuantityLines.new,
      ),
    );
  }
}

/// One line per item. Units differ, so quantities are never totalled.
class QuantityLines extends StatelessWidget {
  const QuantityLines(this.quantities, {super.key});
  final ListingQuantities quantities;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (quantities.shipments.isEmpty) Text(copy.noQuantitiesRecorded),
        for (final shipment in quantities.shipments) ...[
          const SizedBox(height: ShehnatSpace.space1),
          Semantics(
            header: true,
            child: Text(
              copy.shipmentNumber('${shipment.number}'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          if (shipment.items.isEmpty)
            Text(copy.noQuantitiesRecordedForThisShipment),
          for (final item in shipment.items)
            Text('${shownQuantity(item.quantity)} ${item.unit}'),
        ],
      ],
    );
  }
}

class ShipmentCollectionView extends StatelessWidget {
  const ShipmentCollectionView({super.key, required this.collection});
  final ShipmentCollection? collection;

  @override
  Widget build(BuildContext context) {
    final value = collection;
    if (value == null) {
      return Text(InvestorStrings.of(context).collectionInformationUnavailable);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(InvestorStrings.of(context).collectionStatus(value.label)),
        Text(
          InvestorStrings.of(context).collectionClosed(
            value.closed
                ? InvestorStrings.of(context).yes
                : InvestorStrings.of(context).no,
          ),
        ),
        ShehnatMetricGroup(
          minimumCellWidth: 136,
          maxColumns: 2,
          items: [
            if (value.expectedSaleCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoExpectedShipmentSale,
                usdFromCents(value.expectedSaleCents!),
                numeric: true,
              ),
            if (value.invoiceAmountCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoConfirmedShipmentInvoice,
                usdFromCents(value.invoiceAmountCents!),
                numeric: true,
              ),
            if (value.receivedCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoRecordedShipmentReceipts,
                usdFromCents(value.receivedCents!),
                numeric: true,
              ),
            if (value.approvedShortfallCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoApprovedShipmentShortfall,
                usdFromCents(value.approvedShortfallCents!),
                numeric: true,
              ),
            if (value.outstandingCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoOutstandingShipmentCollection,
                usdFromCents(value.outstandingCents!),
                numeric: true,
              ),
          ],
        ),
      ],
    );
  }
}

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
