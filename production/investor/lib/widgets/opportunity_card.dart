import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/card_quantities.dart' show shownQuantity;
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/opportunity_card_surface.dart';
import 'package:shehnat_investor/widgets/home_maritime_hero.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/home_opportunity_card.dart';
part 'widget_parts/opportunity_card.dart';
part 'widget_parts/opportunity_journey.dart';
part 'widget_parts/opportunity_figures.dart';
part 'widget_parts/sailing_ship.dart';

/// The words for a listing's recorded funding status.
String fundingStatusLabel(
  InvestorStrings copy,
  String status,
  String remainingCents,
) => switch (status) {
  'live' when BigInt.parse(remainingCents) > BigInt.zero => copy.fundingOpen,
  'live' => copy.fundingFull,
  'expired' => copy.fundingExpired,
  'cancelled' => copy.fundingCancelled,
  'sold' => copy.fundingSold,
  'completed' || 'funded' => copy.fundingClosed,
  _ => copy.fundingUnavailable,
};
