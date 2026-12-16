import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
export 'package:shehnat_investor/features/withdrawal/presentation/withdrawal_page.dart';
export 'package:shehnat_investor/features/withdrawal/presentation/bank_accounts_page.dart';
export 'package:shehnat_investor/participation/pages.dart';
export 'package:shehnat_investor/features/top_up/presentation/top_up_page.dart';
export 'package:shehnat_investor/features/notifications/presentation/notifications_page.dart';
export 'package:shehnat_investor/features/documents/presentation/document_inventory_page.dart';
export 'package:shehnat_investor/features/equity/presentation/equity_pages.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/features/profile/presentation/profile_details.dart';
import 'package:shehnat_investor/features/profile/presentation/local_appearance_preferences.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
export 'package:shehnat_investor/features/kyc/presentation/kyc_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocProvider, BlocBuilder, ReadContext, WatchContext;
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

class KycStatusPage extends StatelessWidget {
  const KycStatusPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider<ReadBloc<RegistrationStates>>(
    key: ObjectKey(context.watch<InvestorApi>()),
    create: (_) => ReadBloc<RegistrationStates>(() => loadRegistrationStates(context.read<InvestorApi>()))..add(const ReadRequested()),
    child: const _KycStatusView(),
  );
}

class _KycStatusView extends StatelessWidget {
  const _KycStatusView();
  @override
  Widget build(BuildContext context) {
    final screen = screenById('REG-12');
    
    return ScaffoldPage(
      screenId: screen.id,
      illustration: ShehnatArt.documents,
      title: InvestorStrings.of(context).screenTitle(screen.id),
      purpose: InvestorStrings.of(context).screenPurpose(screen.id),
      children: [
        BlocBuilder<ReadBloc<RegistrationStates>, ReadState<RegistrationStates>>(
          builder: (context, state) => switch (state) {
          ReadLoading<RegistrationStates>() => const InvestorLoading(showLabel:false),
          ReadFailed<RegistrationStates>() => InvestorNotice(message:InvestorStrings.of(context).unableToLoadVerificationStatus,tone:ShehnatCalloutTone.error),
          ReadReady<RegistrationStates>(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusLine(label: InvestorStrings.of(context).identityVerification(registrationStatusLabel(value.party.kycStatus))),
              if (value.applications.isEmpty) ShehnatEmptyState(title:InvestorStrings.of(context).noIdentityApplicationHasBeen,illustration:ShehnatArt.verification),
              for (final item in value.applications) ...[
                const SizedBox(height: 12),
                ShehnatFact(InvestorStrings.of(context).applicationRevision('${item.currentRevision}'),separator: ': '),
                StatusLine(label: registrationStatusLabel(item.status)),
                if ((item.status == 'returned' || item.status == 'rejected') && item.decisionReason != null)
                  Text(item.decisionReason!),
                Text(registrationActionMessage(item)),
                if(item.canSubmit)ScreenButton(label:item.status=='returned'?InvestorStrings.of(context).kycCorrectApplication:InvestorStrings.of(context).kycContinueApplication,
                  onPressed:()=>context.go('/kyc')),
              ],
            ],
          ),
          },
        ),
        const SizedBox(height: 12),
        if(context.watch<AccessBloc>().state.canOpenWalletCommands)
          ScreenButton(label:InvestorStrings.of(context).setUpVerifiedBankAccounts,illustration:ShehnatArt.bank,onPressed:()=>context.push('/profile/bank-accounts')),
        ScreenButton(label: InvestorStrings.of(context).refreshStatus, onPressed: () {
          context.read<ReadBloc<RegistrationStates>>().add(const ReadRequested());
          context.read<AccessBloc>().add(const AccessRefreshRequested());
        }),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, state) {
    final screen = screenById('PROF-01');
    final equityAccess = context.watch<AccessBloc>().state.canAccessEquity;
    return ScaffoldPage(
      screenId: screen.id,
      illustration: ShehnatArt.profile,
      title: InvestorStrings.of(context).screenTitle(screen.id),
      purpose: InvestorStrings.of(context).screenPurpose(screen.id),
      children: [
        const SizedBox(height: 12),
        ShehnatHeading('Your account'),
        BlocBuilder<AccessBloc,AccessState>(builder:(context,access)=>StatusLine(label:
          access is AccessReady?InvestorStrings.of(context).identityVerification(registrationStatusLabel(access.party.kycStatus)):
          access is AccessLoading?InvestorStrings.of(context).loadingVerificationStatus:InvestorStrings.of(context).verificationStatusUnavailable)),
        ScreenButton(label:InvestorStrings.of(context).refreshVerification,onPressed:()=>context.read<AccessBloc>().add(const AccessRefreshRequested())),
        const ShehnatPanel(child: ProfileDetails()),
        ShehnatHeading('Make it yours'),
        const LocalAppearancePanel(),
        ShehnatHeading('Explore and learn'),
        ScreenButton(label: 'SHEHNAT Guide',
          onPressed: () => context.push('/profile/guide')),
        if (context.watch<AccessBloc>().state is AccessReady &&
            !context.watch<AccessBloc>().state.canOpenWalletCommands)
          TextButton(onPressed: () => context.push('/profile/guide?context=verificationRequired'),
            child: const Text('Learn about verification')),
        if (context.read<DemoEntry?>() != null || context.read<DemoControls?>() != null)
          TextButton(onPressed: () => context.push('/profile/guide?context=demo'),
            child: const Text('Learn about demo mode')),
        if (context.read<DemoEntry?>() case final entry?)
          ShehnatPanel(child: SwitchListTile(
            key: const Key('demo-mode-switch'),
            value: false,
            title: Text(InvestorStrings.of(context).demoMode),
            subtitle: Text(InvestorStrings.of(context).demoModeDescription),
            onChanged: (enabled) { if (enabled) entry.enter(); },
          )),
        if (context.read<DemoControls?>() case final demo?)
          ShehnatPanel(child: SwitchListTile(
            key: const Key('demo-mode-switch'),
            value: true,
            title: Text(InvestorStrings.of(context).demoMode),
            subtitle: Text(InvestorStrings.of(context).demoBanner),
            onChanged: (enabled) { if (!enabled) demo.exit(); },
          )),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatHeading('Account services'),
        if(context.watch<AccessBloc>().state.canOpenWalletCommands)
          ScreenButton(label:InvestorStrings.of(context).bankAccounts,illustration:ShehnatArt.bank,onPressed:()=>context.push('/profile/bank-accounts')),
        ScreenButton(label:InvestorStrings.of(context).notifications,illustration:ShehnatArt.notification,onPressed:()=>context.push('/profile/notifications')),
        ScreenButton(label:InvestorStrings.of(context).myDocuments,illustration:ShehnatArt.documents,onPressed:()=>context.push('/profile/documents')),
        const SizedBox(height: 12),
        ScreenButton(
          label: InvestorStrings.of(context).kycDocuments, illustration: ShehnatArt.documents,
          onPressed: () => context.push('/kyc'),
        ),
        ScreenButton(
          label: InvestorStrings.of(context).kycStatus, illustration: ShehnatArt.verification,
          onPressed: () => context.push('/kyc/status'),
        ),
        if (equityAccess) ...[
          ShehnatHeading('Your ownership'),
          ScreenButton(
            label: InvestorStrings.of(context).equityDashboard, illustration: ShehnatArt.portfolio,
            onPressed: () => context.push('/profile/equity'),
          ),
        ],
        ShehnatHeading('Account controls'),
        if (context.read<DemoControls?>() case final demo?) ...[
          ScreenButton(
            label: InvestorStrings.of(context).resetDemo,
            onPressed: () => _confirmReset(context, demo),
          ),
          if (demo.signOut != null)
            ScreenButton(label: InvestorStrings.of(context).signOut, onPressed: demo.signOut),
        ] else
          ScreenButton(
            label: InvestorStrings.of(context).signOut,
            variant: ShehnatButtonVariant.secondary,
            onPressed: () => BlocProvider.of<AuthBloc>(context).add(
              const AuthSignOutRequested(),
            ),
          ),
      ],
    );
    },
  );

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

