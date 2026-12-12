export 'package:shehnat_investor/participation/pages.dart';
export 'package:shehnat_investor/features/notifications/presentation/notifications_page.dart';
import 'package:flutter/foundation.dart';
import 'package:shehnat_investor/features/profile/presentation/profile_details.dart';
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
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/shared.dart';

class AddFundsPage extends StatelessWidget {
  const AddFundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('WAL-02');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
    );
  }
}

class WithdrawPage extends StatelessWidget {
  const WithdrawPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('WAL-05');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
    );
  }
}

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
      title: screen.title,
      purpose: screen.purpose,
      children: [
        BlocBuilder<ReadBloc<RegistrationStates>, ReadState<RegistrationStates>>(
          builder: (context, state) => switch (state) {
          ReadLoading<RegistrationStates>() => const CircularProgressIndicator(),
          ReadFailed<RegistrationStates>() => const Text('Unable to load verification status. Sign in again if your session expired.'),
          ReadReady<RegistrationStates>(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusLine(label: 'Identity verification: ${registrationStatusLabel(value.party.kycStatus)}'),
              if (value.applications.isEmpty) const Text('No identity application has been submitted.'),
              for (final item in value.applications) ...[
                const SizedBox(height: 12),
                Text('Application · Revision ${item.currentRevision}'),
                StatusLine(label: registrationStatusLabel(item.status)),
                if ((item.status == 'returned' || item.status == 'rejected') && item.decisionReason != null)
                  Text(item.decisionReason!),
                Text(registrationActionMessage(item)),
              ],
            ],
          ),
          },
        ),
        const SizedBox(height: 12),
        ScreenButton(label: 'Refresh status', onPressed: () {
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
    final preview = state is AuthAuthenticated && state.equityPreview;
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        const SizedBox(height: 12),
        BlocBuilder<AccessBloc,AccessState>(builder:(context,access)=>StatusLine(label:
          access is AccessReady?'Identity verification: ${registrationStatusLabel(access.party.kycStatus)}':
          access is AccessLoading?'Loading verification status':'Verification status unavailable')),
        ScreenButton(label:'Refresh verification',onPressed:()=>context.read<AccessBloc>().add(const AccessRefreshRequested())),
        const ProfileDetails(),
        ScreenButton(label:'Notifications',onPressed:()=>context.push('/profile/notifications')),
        const SizedBox(height: 12),
        ScreenButton(
          label: 'KYC documents',
          onPressed: () => context.push('/kyc'),
        ),
        ScreenButton(
          label: 'KYC status',
          onPressed: () => context.push('/kyc/status'),
        ),
        if (kDebugMode)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Preview equity screens'),
            value: preview,
            onChanged: (value) {
              BlocProvider.of<AuthBloc>(context).add(AuthEquityPreviewChanged(value));
            },
          ),
        if (preview)
          ScreenButton(
            label: 'Equity dashboard',
            onPressed: () => context.push('/profile/equity'),
          ),
        ScreenButton(
          label: 'Sign out',
          onPressed: () => BlocProvider.of<AuthBloc>(context).add(
            const AuthSignOutRequested(),
          ),
        ),
      ],
    );
    },
  );
}

class EquityPage extends StatelessWidget {
  const EquityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('EQ-01');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        const Text('This preview is local. The server has no equity flag yet.'),
        const SizedBox(height: 12),
        ScreenButton(
          label: 'Treasury profit',
          onPressed: () => context.push('/profile/equity/treasury'),
        ),
      ],
    );
  }
}

class TreasuryProfitPage extends StatelessWidget {
  const TreasuryProfitPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('EQ-07');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
    );
  }
}
