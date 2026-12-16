import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

/// A presentation-only classification. Never use this to authorize a route or
/// command. AccessBloc and the server remain authoritative.
enum CompanionStatus { checking, unavailable, verification, review, correction, restricted, ready }

class CompanionPresentation {
  const CompanionPresentation(this.status, {this.name});
  final CompanionStatus status;
  final String? name;

  factory CompanionPresentation.fromAccess(AccessState access, String? accountId) {
    if (accountId == null) {
      return const CompanionPresentation(CompanionStatus.unavailable);
    }
    if (access is AccessLoading) {
      return const CompanionPresentation(CompanionStatus.checking);
    }
    if (access is! AccessReady ||
        access.account.id != accountId ||
        access.account.accountType != 'customer' ||
        access.account.partyId != access.party.id) {
      return const CompanionPresentation(CompanionStatus.unavailable);
    }
    final party = access.party;
    final first = party.firstName?.trim();
    final display = party.displayName.trim();
    final name = first != null && first.isNotEmpty
        ? first
        : display.isNotEmpty ? display : null;
    final status = switch (party.status) {
      'active' => switch (party.kycStatus) {
        'not_submitted' || 'draft' || 'expired' => CompanionStatus.verification,
        'pending' || 'submitted' || 'under_review' => CompanionStatus.review,
        'returned' => CompanionStatus.correction,
        'rejected' || 'withdrawn' => CompanionStatus.restricted,
        'approved' => access.canOpenWalletCommands
            ? CompanionStatus.ready : CompanionStatus.restricted,
        _ => CompanionStatus.unavailable,
      },
      _ => CompanionStatus.restricted,
    };
    return CompanionPresentation(status, name: name);
  }

  bool get showVerification => switch (status) {
    CompanionStatus.verification || CompanionStatus.review ||
    CompanionStatus.correction || CompanionStatus.restricted => true,
    _ => false,
  };

  String message(InvestorStrings copy) => switch (status) {
    CompanionStatus.checking => copy.companionChecking,
    CompanionStatus.unavailable => copy.companionUnavailable,
    CompanionStatus.verification => copy.companionVerification,
    CompanionStatus.review => copy.companionReview,
    CompanionStatus.correction => copy.companionCorrection,
    CompanionStatus.restricted => copy.companionRestricted,
    CompanionStatus.ready => copy.companionOverview,
  };
}

/// Reads only the current authenticated scope. No additional API call, cache,
/// preference or permission is created.
class InvestorCompanionHeader extends StatelessWidget {
  const InvestorCompanionHeader({super.key, this.showAction = true});
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final accountId = session is AuthAuthenticated &&
            auth.isCurrentSession(session.account)
        ? session.account.accountId : null;
    final access = context.watch<AccessBloc>().state;
    final presentation = CompanionPresentation.fromAccess(access, accountId);
    return ShehnatPersonalHeader(
      presentation: presentation,
      onViewVerification: () => context.push('/kyc/status'),
      showAction: showAction,
    );
  }
}

/// Quiet, transparent, wrap-safe presentation; no decorative status claim.
class ShehnatPersonalHeader extends StatelessWidget {
  const ShehnatPersonalHeader({
    super.key,
    required this.presentation,
    required this.onViewVerification,
    this.showAction = true,
  });
  final CompanionPresentation presentation;
  final VoidCallback onViewVerification;
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final tokens = ShehnatTokens.of(context);
    final name = presentation.name;
    return Column(
      key: const Key('investor-companion-header'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            name == null ? copy.companionWelcome : copy.companionGreeting(name),
            style: text.headlineSmall,
          ),
        ),
        const SizedBox(height: ShehnatSpace.space1),
        Semantics(
          liveRegion: true,
          child: Text(
            presentation.message(copy),
            style: text.bodyMedium?.copyWith(color: tokens.ink),
          ),
        ),
        if (showAction && presentation.showVerification)
          TextButton(
            onPressed: onViewVerification,
            child: Text(copy.companionStatusAction),
          ),
      ],
    );
  }
}
