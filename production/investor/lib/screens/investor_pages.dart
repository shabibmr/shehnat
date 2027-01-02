import 'package:shehnat_investor/widgets/gold_border.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
export 'package:shehnat_investor/features/withdrawal/presentation/withdrawal_page.dart';
export 'package:shehnat_investor/features/withdrawal/presentation/bank_accounts_page.dart';
export 'package:shehnat_investor/participation/pages.dart';
export 'package:shehnat_investor/features/top_up/presentation/top_up_page.dart';
export 'package:shehnat_investor/features/notifications/presentation/notifications_page.dart';
export 'package:shehnat_investor/features/documents/presentation/document_inventory_page.dart';
export 'package:shehnat_investor/features/equity/presentation/equity_pages.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:shehnat_investor/features/profile/presentation/bloc/profile_event.dart';
export 'package:shehnat_investor/features/profile/presentation/personal_details_page.dart';
import 'package:shehnat_investor/features/profile/presentation/profile_details.dart';
import 'package:shehnat_investor/features/profile/presentation/profile_name.dart';
import 'package:shehnat_investor/features/profile/presentation/profile_row.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
export 'package:shehnat_investor/features/activity/presentation/activity_page.dart';
export 'package:shehnat_investor/features/settings/presentation/settings_page.dart';
export 'package:shehnat_investor/features/profile/presentation/reports/account_statement_page.dart';
export 'package:shehnat_investor/features/profile/presentation/reports/my_trades_page.dart';
export 'package:shehnat_investor/features/profile/presentation/reports/gains_and_losses_page.dart';
export 'package:shehnat_investor/features/profile/presentation/reports/profit_and_loss_statement_page.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
export 'package:shehnat_investor/features/kyc/presentation/kyc_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocProvider, BlocBuilder, ReadContext, WatchContext;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/registration/registration_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_investor/features/kyc/presentation/kyc_renewal_section.dart';
import 'package:shehnat_investor/features/kyc/presentation/verification_status_card.dart';
import 'package:shehnat_investor/models/records.dart';

class KycStatusPage extends StatelessWidget {
  const KycStatusPage({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocProvider<ReadBloc<RegistrationStates>>(
        key: ObjectKey(context.watch<InvestorApi>()),
        create: (_) => ReadBloc<RegistrationStates>(
          () => loadRegistrationStates(context.read<InvestorApi>()),
        )..add(const ReadRequested()),
        child: const _KycStatusView(),
      );
}

class _KycStatusView extends StatelessWidget {
  const _KycStatusView();
  @override
  Widget build(BuildContext context) {
    final screen = screenById('REG-12');

    return JourneyPage(
      id: screen.id,
      title: InvestorStrings.of(context).screenTitle(screen.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        BlocBuilder<
          ReadBloc<RegistrationStates>,
          ReadState<RegistrationStates>
        >(
          builder: (context, state) => switch (state) {
            ReadLoading<RegistrationStates>() => const InvestorLoading(
              showLabel: false,
            ),
            ReadFailed<RegistrationStates>() => InvestorNotice(
              message: InvestorStrings.of(context)
                  .unableToLoadVerificationStatus,
              tone: ShehnatCalloutTone.error,
            ),
            ReadReady<RegistrationStates>(:final value) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VerificationStatusCard(
                  title: InvestorStrings.of(context).infoApplicationStatus,
                  label: InvestorStrings.of(context).identityVerification(
                    registrationStatusLabel(effectiveVerificationStatus(value)),
                  ),
                  status: effectiveVerificationStatus(value),
                  restricted: value.party.status != 'active',
                  reason: switch (value.applications.firstOrNull) {
                    KycApplication(:final status, :final decisionReason)
                        when (status == 'returned' || status == 'rejected') &&
                            status == effectiveVerificationStatus(value) =>
                      decisionReason,
                    _ => null,
                  },
                  onOpenApplication: () => context.push('/kyc'),
                ),
                if (value.party.status == 'active' &&
                    value.party.kycStatus == 'approved')
                  KycRenewalSection(api: context.read<InvestorApi>()),
                if (value.applications.isEmpty)
                  ShehnatEmptyState(
                    title: InvestorStrings.of(context)
                        .noIdentityApplicationHasBeen,
                    illustration: ShehnatArt.verification,
                  ),
                for (final item in value.applications.skip(1))
                  Padding(
                    padding: const EdgeInsets.only(top: ShehnatSpace.space1),
                    child: InvestorCompactPanel(
                      title: InvestorStrings.of(context).application,
                      child: StatusLine(
                        label: registrationStatusLabel(item.status),
                      ),
                    ),
                  ),
              ],
            ),
          },
        ),
        const SizedBox(height: 12),
        if (context.watch<AccessBloc>().state.canOpenWalletCommands)
          ScreenButton(
            label: InvestorStrings.of(context).setUpVerifiedBankAccounts,
            illustration: ShehnatArt.bank,
            onPressed: () => context.push('/profile/bank-accounts'),
          ),
        ScreenButton(
          label: InvestorStrings.of(context).refreshStatus,
          variant: ShehnatButtonVariant.secondary,
          onPressed: () {
            context.read<ReadBloc<RegistrationStates>>().add(
              const ReadRequested(),
            );
            context.read<AccessBloc>().add(const AccessRefreshRequested());
          },
        ),
      ],
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, state) => ProfileDetails(
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final access = context.watch<AccessBloc>().state;
    final signedIn = context.watch<AuthBloc>().state is AuthAuthenticated;
    final demo = context.read<DemoControls?>();
    final entry = context.read<DemoEntry?>();
    return JourneyPage(
      id: 'PROF-01',
      title: copy.screenTitle('PROF-01'),
      pullToRefresh: true,
      refresh: () {
        context.read<AccessBloc>().add(const AccessRefreshRequested());
        context.read<ProfileBloc?>()?.add(const ProfileRefreshRequested());
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShehnatSpace.space3,
        children: [
          Material(
            color: ShehnatTokens.of(context).surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ShehnatRadius.card),
              side: GoldBorders.side,
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (signedIn) const ProfileName(),
                  ProfileRow(
                    icon: access is AccessReady &&
                            access.party.kycStatus == 'approved'
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    label: access is AccessReady
                        ? copy.identityVerification(
                            registrationStatusLabel(access.party.kycStatus),
                          )
                        : access is AccessLoading
                        ? copy.loadingVerificationStatus
                        : copy.verificationStatusUnavailable,
                    onTap: () => context.push('/kyc/status'),
                  ),
                  if (access is! AccessReady && access is! AccessLoading)
                    ScreenButton(
                      label: copy.retry,
                      variant: ShehnatButtonVariant.secondary,
                      onPressed: () => context.read<AccessBloc>().add(
                        const AccessRefreshRequested(),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Material(
            color: ShehnatTokens.of(context).surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ShehnatRadius.card),
              side: GoldBorders.side,
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (signedIn)
                    ProfileRow(
                      label: copy.personalDetails,
                      onTap: () async {
                        await context.push('/profile/details');
                        if (context.mounted) {
                          context.read<ProfileBloc?>()?.add(
                            const ProfileRefreshRequested(),
                          );
                        }
                      },
                    ),
                  if (access.canOpenWalletCommands)
                    ProfileRow(
                      label: copy.bankAccounts,
                      onTap: () => context.push('/profile/bank-accounts'),
                    ),
                  ProfileRow(
                    label: copy.myDocuments,
                    onTap: () => context.push('/profile/documents'),
                  ),
                  ProfileRow(
                    label: copy.kycDocuments,
                    onTap: () => context.push('/kyc'),
                  ),
                  ProfileRow(
                    label: copy.screenTitle('PROF-04'),
                    onTap: () => context.push('/profile/activity'),
                  ),
                  ProfileRow(
                    label: copy.notifications,
                    onTap: () => context.push('/profile/notifications'),
                  ),
                  ProfileRow(
                    label: copy.screenTitle('PROF-05'),
                    onTap: () => context.push('/profile/settings'),
                  ),
                ],
              ),
            ),
          ),
          Material(
            color: ShehnatTokens.of(context).surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ShehnatRadius.card),
              side: GoldBorders.side,
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ShehnatSectionHeader(title: copy.accountReportsSection),
                  ProfileRow(
                    label: copy.accountStatement,
                    onTap: () => context.push('/profile/account-statement'),
                  ),
                  ProfileRow(
                    label: copy.myTrades,
                    onTap: () => context.push('/profile/my-trades'),
                  ),
                  ProfileRow(
                    label: copy.gainsAndLossesReport,
                    onTap: () => context.push('/profile/gains-and-losses'),
                  ),
                  ProfileRow(
                    label: copy.profitAndLossStatement,
                    onTap: () => context.push('/profile/profit-and-loss'),
                  ),
                ],
              ),
            ),
          ),
          if (demo != null || entry != null)
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const Key('demo-mode-switch'),
                contentPadding: EdgeInsets.zero,
                value: demo != null,
                title: Text(copy.demoMode),
                subtitle: Text(copy.demoModeDescription),
                onChanged: (enabled) {
                  if (demo == null) {
                    if (enabled) entry!.enter();
                  } else if (!enabled) {
                    demo.exit();
                  }
                },
              ),
            ),
          if (demo != null) ...[
            ProfileRow(
              label: copy.resetDemo,
              chevron: false,
              onTap: () => _confirmReset(context, demo),
            ),
            if (demo.signOut != null)
              ProfileRow(
                label: copy.signOut,
                chevron: false,
                onTap: demo.signOut,
              ),
          ] else
            ProfileRow(
              label: copy.signOut,
              chevron: false,
              onTap: () => BlocProvider.of<AuthBloc>(
                context,
              ).add(const AuthSignOutRequested()),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, DemoControls demo) async {
    final copy = InvestorStrings.of(context);
    final confirmed = await showShehnatConfirmation(
      context,
      title: copy.resetDemo,
      illustration: ShehnatArt.container,
      summary: copy.resetDemoWarning,
      cancelLabel: copy.back,
      confirmLabel: copy.resetDemo,
    );
    if (confirmed) await demo.reset();
  }
}
