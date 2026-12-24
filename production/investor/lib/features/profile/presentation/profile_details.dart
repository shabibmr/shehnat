import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import '../data/profile_repository.dart';
import 'bloc/profile_bloc.dart';
import 'bloc/profile_event.dart';
import 'bloc/profile_state.dart';

class ProfileDetails extends StatelessWidget {
  const ProfileDetails({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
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
      child: const _ProfileForm(),
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm();
  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _name = TextEditingController();
  ProfileSnapshot? _shown;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  ShehnatDisplayValue _detail(
    BuildContext context,
    String label,
    Object? value,
  ) => ShehnatDisplayValue(
    label,
    value is String && value.trim().isNotEmpty
        ? value
        : InvestorStrings.of(context).infoNotProvided,
  );
  @override
  Widget build(BuildContext context) => BlocConsumer<ProfileBloc, ProfileState>(
    listener: (context, state) {
      if (state.saved) {
        context.read<AccessBloc>().add(const AccessRefreshRequested());
      }
    },
    builder: (context, state) {
      final data = state.snapshot;
      if (data != null && !identical(data, _shown)) {
        _shown = data;
        _name.text = data.party.displayName;
      }
      if (data == null) {
        _shown = null;
        _name.clear();
      }
      final identity = data?.identity;
      final address = identity?['address'];
      final mobile = identity?['mobile'];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatSectionHeader(
            title: InvestorStrings.of(context).personalDetails,
          ),
          if (state.busy) const InvestorLoading(showLabel: false),
          if (state.message != null)
            Semantics(
              liveRegion: true,
              child: Text(state.message!, key: const Key('profile-message')),
            ),
          if (data != null) ...[
            InvestorArtPanel(
              title: InvestorStrings.of(context).infoProfileName,
              illustration: ShehnatArt.profile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('profile-display-name'),
                    controller: _name,
                    enabled: state.canEdit,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: InvestorStrings.of(context).displayName,
                    ),
                  ),
                  ScreenButton(
                    label: InvestorStrings.of(context).saveDisplayName,
                    onPressed: state.canEdit
                        ? () => context.read<ProfileBloc>().add(
                            ProfileDisplayNameSaved(_name.text),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: ShehnatSpace.space2),
            Text(
              InvestorStrings.of(context).verifiedIdentityFieldsAreRead,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            ShehnatDetailSection(
              title: InvestorStrings.of(context).infoVerifiedIdentity,
              items: [
                _detail(
                  context,
                  InvestorStrings.of(context).firstName,
                  data.party.firstName,
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).lastName,
                  data.party.lastName,
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).dateOfBirth,
                  identity?['dateOfBirth'] is String
                      ? formatDateText(identity!['dateOfBirth'] as String)
                      : null,
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).nationalityLabel,
                  data.countryName(identity?['nationalityId']),
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).residenceLabel,
                  data.countryName(identity?['residenceId']),
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).mobile,
                  mobile is Map ? mobile['value'] : null,
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).mobileVerification,
                  mobile is Map && mobile['verified'] == true
                      ? InvestorStrings.of(context).verified
                      : InvestorStrings.of(context).notVerified,
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).address,
                  address is Map
                      ? [
                              address['line1'],
                              address['line2'],
                              address['city'],
                              address['region'],
                              address['postalCode'],
                            ]
                            .whereType<String>()
                            .where((s) => s.isNotEmpty)
                            .join(', ')
                      : null,
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).occupation,
                  identity?['occupation'],
                ),
                _detail(
                  context,
                  InvestorStrings.of(context).sourceOfFunds,
                  identity?['sourceOfFunds'],
                ),
              ],
            ),
          ],
          ScreenButton(
            label: InvestorStrings.of(context).refreshPersonalDetails,
            variant: ShehnatButtonVariant.secondary,
            onPressed: state.busy
                ? null
                : () => context.read<ProfileBloc>().add(
                    const ProfileRefreshRequested(),
                  ),
          ),
        ],
      );
    },
  );
}
