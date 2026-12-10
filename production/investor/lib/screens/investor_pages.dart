export 'package:shehnat_investor/participation/pages.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocProvider, BlocBuilder;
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

class KycPage extends StatelessWidget {
  const KycPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('REG-04');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: const [
        Text(
          'POST /api/v1/me/documents accepts PDF, JPEG or PNG up to 5 MiB. POST /api/v1/me/applications/:id/submit sends the identity fields. Uploads fail closed until the scanner is configured.',
        ),
      ],
    );
  }
}

class KycStatusPage extends StatelessWidget {
  const KycStatusPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('REG-12');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: const [
        StatusLine(label: 'KYC status is not loaded'),
        Text(
          'GET /api/v1/me/party returns kyc_status. GET /api/v1/me/applications lists the identity application.',
        ),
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
        const StatusLine(label: 'KYC status is not loaded'),
        const Text('Notifications will list here when the inbox API exists.'),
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
