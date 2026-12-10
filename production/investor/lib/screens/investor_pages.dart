import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/widgets/shared.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('DASH-01');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        const AsyncBody(
          loading: false,
          empty: true,
          emptyMessage: 'Live listings load from the API.',
          child: SizedBox.shrink(),
        ),
        ScreenButton(
          label: 'Open a sample shipment',
          onPressed: () => context.go('/shipments/$sampleListingId'),
        ),
      ],
    );
  }
}

class ShipmentsPage extends StatelessWidget {
  const ShipmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('SHP-01');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        const AsyncBody(
          loading: false,
          empty: true,
          emptyMessage: 'Live shipments load from the API.',
          child: SizedBox.shrink(),
        ),
        ScreenButton(
          label: 'Open a sample shipment',
          onPressed: () => context.push('/shipments/$sampleListingId'),
        ),
      ],
    );
  }
}

class ShipmentDetailPage extends StatelessWidget {
  const ShipmentDetailPage({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context) {
    final screen = screenById('SHP-03');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        Text('Listing $listingId'),
        const SizedBox(height: 12),
        const Text(
          'Live calls: GET /api/v1/listings/:id/funding. A full investor detail route is not on the server.',
        ),
        const SizedBox(height: 12),
        ScreenButton(
          label: 'Invest',
          onPressed: () => context.push('/shipments/$listingId/invest'),
        ),
      ],
    );
  }
}

class InvestPage extends StatelessWidget {
  const InvestPage({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context) {
    final screen = screenById('SHP-11');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        Text('Listing $listingId'),
        const SizedBox(height: 12),
        const StatusLine(
          label: 'Financial execution is disabled',
          tone: StatusTone.warning,
        ),
        const Text(
          'POST /api/v1/listings/:id/contributions with amountCents and an Idempotency-Key.',
        ),
      ],
    );
  }
}

class PortfolioPage extends StatelessWidget {
  const PortfolioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('INV-01');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        ScreenButton(
          label: 'Open a sample investment',
          onPressed: () => context.push('/portfolio/$sampleListingId'),
        ),
      ],
    );
  }
}

class InvestmentDetailPage extends StatelessWidget {
  const InvestmentDetailPage({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context) {
    final screen = screenById('INV-03');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        Text('Listing $listingId'),
        const SizedBox(height: 12),
        const Text(
          'Progress and the return statement wait on portfolio and settlement APIs.',
        ),
      ],
    );
  }
}

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('WAL-01');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        const AsyncBody(
          loading: false,
          empty: true,
          emptyMessage: 'No wallet statement loaded.',
          child: SizedBox.shrink(),
        ),
        ScreenButton(
          label: 'Add funds',
          onPressed: () => context.push('/wallet/add'),
        ),
        ScreenButton(
          label: 'Withdraw',
          onPressed: () => context.push('/wallet/withdraw'),
        ),
      ],
    );
  }
}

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
  Widget build(BuildContext context) {
    final screen = screenById('PROF-01');
    final session = context.watch<SessionBloc>().state;
    final api = context.read<InvestorApi>();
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
              context.read<SessionBloc>().add(SessionEquityPreviewChanged(value));
            },
          ),
        if (session.equityAccess)
          ScreenButton(
            label: 'Equity dashboard',
            onPressed: () => context.push('/profile/equity'),
          ),
        ScreenButton(
          label: 'Sign out',
          onPressed: () => context.read<SessionBloc>().add(const SessionSignOutRequested()),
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
