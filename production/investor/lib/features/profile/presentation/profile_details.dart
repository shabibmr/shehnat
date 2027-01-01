import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';

import '../data/profile_repository.dart';
import 'bloc/profile_bloc.dart';
import 'bloc/profile_event.dart';

/// Holds the signed-in account's profile for the widgets below it.
class ProfileDetails extends StatelessWidget {
  const ProfileDetails({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return child;
    final account = auth.account;
    final api = context.watch<InvestorApi>();
    final authBloc = context.read<AuthBloc>();
    final session = context.read<SessionRepository?>();
    return BlocProvider(
      key: ObjectKey(api),
      create: (_) => ProfileBloc(
        ProfileRepository(api, account.accountId),
        isCurrent: () {
          final now = authBloc.state;
          return now is AuthAuthenticated &&
              identical(now.account, account) &&
              (session is! ObservableGoogleSessionRepository ||
                  session.currentIdentity == account.providerUid);
        },
      )..add(const ProfileRefreshRequested()),
      child: child,
    );
  }
}
