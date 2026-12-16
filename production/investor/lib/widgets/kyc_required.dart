import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

String? _unfinishedKyc(BuildContext context) {
  final access = context.watch<AccessBloc?>()?.state;
  return access is AccessReady && access.party.kycStatus != 'approved'
      ? access.party.kycStatus
      : null;
}

/// True when the server refused [error]'s request and unfinished KYC is why.
bool refusedForKyc(BuildContext context, Object? error) {
  final unfinished = kycUnfinished(context);
  return unfinished && error is ApiException && error.status == 403;
}

bool kycUnfinished(BuildContext context) => _unfinishedKyc(context) != null;

/// Plain words and one next step, in place of a refused screen section.
class KycRequired extends StatelessWidget {
  const KycRequired({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final (title, body, action, path) = switch (_unfinishedKyc(context)) {
      'pending' || 'submitted' || 'under_review' => (
        copy.kycReviewTitle,
        copy.kycReviewBody,
        copy.kycViewStatus,
        '/kyc/status',
      ),
      'returned' => (
        copy.kycUpdateTitle,
        copy.kycUpdateBody,
        copy.kycUpdateAction,
        '/kyc',
      ),
      'rejected' || 'withdrawn' => (
        copy.kycCheckTitle,
        copy.kycCheckBody,
        copy.kycViewStatus,
        '/kyc/status',
      ),
      _ => (copy.kycTitle, copy.kycBody, copy.kycAction, '/kyc'),
    };
    return InvestorKycCard(
      title: title,
      body: body,
      action: action,
      onPressed: () => context.push(path),
    );
  }
}

class InvestorKycCard extends StatelessWidget {
  const InvestorKycCard({
    super.key,
    required this.title,
    required this.body,
    required this.action,
    required this.onPressed,
  });
  final String title, body, action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: ShehnatFitText(
              title,
              style: theme.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 4),
          Text(body, style: theme.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: ShehnatSpace.space2),
          ShehnatButton(label: action, onPressed: onPressed),
        ],
      ),
    );
  }
}
