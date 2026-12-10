export 'package:shehnat_investor/participation/pages.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/registration/registration_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/session/session.dart';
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

class KycStatusPage extends ConsumerWidget {
  const KycStatusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = screenById('REG-12');
    final states = ref.watch(registrationStatesProvider);
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        states.when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const CircularProgressIndicator(),
          error: (_, _) => const Text('Unable to load verification status. Sign in again if your session expired.'),
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusLine(label: 'Identity verification: ${registrationStatusLabel(data.party.kycStatus)}'),
              if (data.applications.isEmpty) const Text('No identity application has been submitted.'),
              for (final item in data.applications) ...[
                const SizedBox(height: 12),
                Text('Application · Revision ${item.currentRevision}'),
                StatusLine(label: registrationStatusLabel(item.status)),
                if ((item.status == 'returned' || item.status == 'rejected') && item.decisionReason != null)
                  Text(item.decisionReason!),
                Text(registrationActionMessage(item)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        ScreenButton(label: 'Refresh status', onPressed: () => ref.invalidate(registrationStatesProvider)),
      ],
    );
  }
}

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = screenById('PROF-01');
    final session = ref.watch(sessionProvider);
    final api = ref.watch(investorApiProvider);
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        Text('API ${api.baseUrl}'),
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
            value: session.equityPreview,
            onChanged: (value) {
              ref.read(sessionProvider.notifier).setEquityPreview(value);
            },
          ),
        if (session.equityAccess)
          ScreenButton(
            label: 'Equity dashboard',
            onPressed: () => context.push('/profile/equity'),
          ),
        ScreenButton(
          label: 'Sign out',
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
        ),
      ],
    );
  }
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
