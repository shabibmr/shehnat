import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';



import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        ReadContext,
        WatchContext;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/term_help.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';

import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';

import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';

import 'journey_page.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  final _statement = GlobalKey();

  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'WAL-01',
    title: InvestorStrings.of(c).wallet,
    refresh: () => c.read<FinancialScope>().refreshWalletReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().wallet,
          builder: (w) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvestorLedgerKpi(
                label: InvestorStrings.of(c).availableWalletBalance,
                cents: w.walletBalanceCents,
                currency: w.currency,
                signature: true,
                illustration: ShehnatArt.wallet,
              ),
              sectionGap,
              ShehnatPanel(
                title: InvestorStrings.of(c).separateHolds,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(InvestorStrings.of(c).holdsNotAvailable),
                    InvestorLedgerRow(
                      label: InvestorStrings.of(c).withdrawalHold,
                      cents: w.withdrawalHoldCents,
                      currency: w.currency,
                    ),
                    InvestorLedgerRow(
                      label: InvestorStrings.of(c).complianceHold,
                      cents: w.complianceHoldCents,
                      currency: w.currency,
                    ),
                  ],
                ),
              ),
              TermHelp(
                title: InvestorStrings.of(c).helpAvailableTitle,
                body: InvestorStrings.of(c).helpAvailableBody,
              ),
              if (w.withdrawalRestricted)
                ShehnatCallout(
                  lead: InvestorStrings.of(c).withdrawalsRestricted,
                  tone: ShehnatCalloutTone.attention,
                  message: InvestorStrings.of(c).yourAccountCurrentlyHasA,
                ),
            ],
          ),
        ),
        sectionGap,
        ShehnatButton(
          label: InvestorStrings.of(c).addFunds,
          illustration: ShehnatArt.addFunds,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/add')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: InvestorStrings.of(c).withdraw,
          illustration: ShehnatArt.withdraw,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/withdraw')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: InvestorStrings.of(c).viewWalletStatement,
          variant: ShehnatButtonVariant.secondary,
          onPressed: () {
            final target = _statement.currentContext;
            if (target != null) Scrollable.ensureVisible(target);
          },
        ),
        sectionGap,
        sectionGap,
        ShehnatSectionHeader(
          key: _statement,
          title: InvestorStrings.of(c).walletTransactionHistory,
        ),
        const SizedBox(height: 16),
        WalletStatementView(
          key: ObjectKey(c.watch<FinancialScope>().walletStatement),
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().walletStatement,
          onExport: (from, through, format) => c
              .read<InvestorApi>()
              .walletStatement(from: from, through: through, format: format),
        ),
      ],
    ),
  );
}
