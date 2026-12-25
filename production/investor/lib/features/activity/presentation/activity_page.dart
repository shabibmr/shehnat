import 'package:flutter_bloc/flutter_bloc.dart' show WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/activity/presentation/account_activity_panel.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/journey_page.dart';

/// Recent wallet entries, requests and messages in one dated list.
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-04',
      title: InvestorStrings.of(context).screenTitle('PROF-04'),
      pullToRefresh: true,
      refresh: () => scope.activity.add(const ReadRequested()),
      child: const AccountActivityPanel(),
    );
  }
}
