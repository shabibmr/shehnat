import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/registration/registration_state.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'bloc/profile_bloc.dart';
import 'bloc/profile_event.dart';
import 'bloc/profile_state.dart';
import 'profile_details.dart';

/// Dedicated screen showing editable display name and recorded user details.
class PersonalDetailsPage extends StatelessWidget {
  const PersonalDetailsPage({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, state) {
      if (state is! AuthAuthenticated) return const SizedBox.shrink();
      return const ProfileDetails(
        child: _PersonalDetailsView(),
      );
    },
  );
}

class _PersonalDetailsView extends StatefulWidget {
  const _PersonalDetailsView();

  @override
  State<_PersonalDetailsView> createState() => _PersonalDetailsViewState();
}

class _PersonalDetailsViewState extends State<_PersonalDetailsView> {
  final _name = TextEditingController();
  Object? _shown;
  bool _editing = false;
  bool _help = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _startEditing(String current) {
    _name.value = TextEditingValue(
      text: current,
      selection: TextSelection.collapsed(offset: current.length),
    );
    setState(() => _editing = true);
  }

  void _cancelEditing(String current) {
    _name.text = current;
    setState(() => _editing = false);
  }

  void _save(BuildContext context) {
    context.read<ProfileBloc>().add(ProfileDisplayNameSaved(_name.text));
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return JourneyPage(
      id: 'PROF-06',
      title: copy.screenTitle('PROF-06'),
      pullToRefresh: true,
      refresh: () => context.read<ProfileBloc>().add(
        const ProfileRefreshRequested(),
      ),
      child: BlocConsumer<ProfileBloc, ProfileState>(
        listener: (context, state) {
          if (state.saved) {
            context.read<AccessBloc>().add(const AccessRefreshRequested());
            if (_editing) setState(() => _editing = false);
          } else if (!state.canEdit && !state.busy && _editing) {
            setState(() => _editing = false);
          }
        },
        builder: (context, state) {
          final data = state.snapshot;
          if (data == null) {
            _shown = null;
            _name.clear();
            _editing = false;
          } else if (!identical(data, _shown)) {
            _shown = data;
            _name.text = data.party.displayName;
            _editing = false;
          }
          final t = ShehnatTokens.of(context);
          final text = Theme.of(context).textTheme;
          final identity = data?.identity;
          final address = identity?['address'];
          final mobile = identity?['mobile'];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ShehnatSpace.space3,
            children: [
              if (state.busy) const InvestorLoading(showLabel: false),
              if (state.message != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.message!,
                    key: const Key('profile-message'),
                    style: text.bodyMedium?.copyWith(
                      color: state.saved ? t.statusPositive : t.statusNegative,
                    ),
                  ),
                ),
              if (data == null && !state.busy)
                ShehnatButton(
                  label: copy.retry,
                  variant: ShehnatButtonVariant.secondary,
                  onPressed: () => context.read<ProfileBloc>().add(
                    const ProfileRefreshRequested(),
                  ),
                ),
              if (data != null) ...[
                _DetailsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: ShehnatSpace.space1,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              copy.displayName,
                              style: text.labelLarge?.copyWith(
                                color: t.inkMuted,
                              ),
                            ),
                          ),
                          if (!state.canEdit)
                            Text(
                              copy.readOnly,
                              style: text.labelMedium?.copyWith(
                                color: t.inkMuted,
                              ),
                            ),
                          IconButton(
                            tooltip: copy.aboutVerifiedDetails,
                            onPressed: () => setState(() => _help = !_help),
                            icon: const Icon(Icons.help_outline),
                          ),
                        ],
                      ),
                      if (_help)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: ShehnatSpace.space1,
                          ),
                          child: Text(
                            copy.verifiedIdentityFieldsAreRead,
                            style: text.bodySmall?.copyWith(color: t.inkMuted),
                          ),
                        ),
                      if (_editing && state.canEdit)
                        KeyedSubtree(
                          key: const PageStorageKey('profile-name-field'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: ShehnatSpace.space1,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('profile-display-name'),
                                      controller: _name,
                                      autofocus: true,
                                      enabled: state.canEdit,
                                      maxLength: 200,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _save(context),
                                      decoration: InputDecoration(
                                        labelText: copy.displayName,
                                        counterText: '',
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: state.canEdit
                                        ? () => _save(context)
                                        : null,
                                    child: Text(copy.save),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      copy.displayNameEditHint,
                                      style: text.bodySmall?.copyWith(
                                        color: t.inkMuted,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    key: const Key('cancel-display-name'),
                                    onPressed: () =>
                                        _cancelEditing(data.party.displayName),
                                    child: Text(copy.cancel),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                data.party.displayName,
                                style: text.titleMedium,
                              ),
                            ),
                            if (state.canEdit)
                              IconButton(
                                key: const Key('edit-display-name'),
                                tooltip: copy.editDisplayName,
                                onPressed: () =>
                                    _startEditing(data.party.displayName),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                _FactsCard(
                  title: copy.sectionIdentity,
                  facts: [
                    (copy.firstName, data.party.firstName),
                    (copy.lastName, data.party.lastName),
                    (
                      copy.dateOfBirth,
                      identity?['dateOfBirth'] is String
                          ? formatDateText(identity!['dateOfBirth'] as String)
                          : null,
                    ),
                    (
                      copy.nationalityLabel,
                      data.countryName(identity?['nationalityId']),
                    ),
                    (
                      copy.residenceLabel,
                      data.countryName(identity?['residenceId']),
                    ),
                  ],
                ),
                _FactsCard(
                  title: copy.sectionContactAndAddress,
                  facts: [
                    (copy.mobile, mobile is Map ? mobile['value'] : null),
                    (
                      copy.mobileVerification,
                      mobile is Map && mobile['value'] != null
                          ? (mobile['verified'] == true
                                ? copy.verified
                                : copy.notVerified)
                          : null,
                    ),
                    (
                      copy.address,
                      address is Map
                          ? [
                                  address['line1'],
                                  address['line2'],
                                  address['city'],
                                  address['region'],
                                  address['postalCode'],
                                  data.countryName(address['countryId']),
                                ]
                                .whereType<String>()
                                .where((s) => s.isNotEmpty)
                                .join(', ')
                          : null,
                    ),
                  ],
                ),
                _FactsCard(
                  title: copy.sectionFinancialBackground,
                  facts: [
                    (copy.occupation, identity?['occupation']),
                    (copy.sourceOfFunds, identity?['sourceOfFunds']),
                  ],
                ),
                _FactsCard(
                  title: copy.sectionAccountInfo,
                  facts: [
                    (copy.accountStatus, copy.recordLabel(data.party.status)),
                    (
                      copy.kycStatus,
                      registrationStatusLabel(data.party.kycStatus),
                    ),
                    (
                      copy.preferredLanguage,
                      _languageLabel(data.party.preferredLanguage),
                    ),
                    (
                      copy.accountType,
                      copy.recordLabel(data.account.accountType),
                    ),
                    (
                      copy.equityAccess,
                      data.party.equityEligible
                          ? copy.eligible
                          : copy.notEligible,
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

String? _languageLabel(String? code) {
  if (code == null || code.trim().isEmpty) return null;
  return switch (code.toLowerCase()) {
    'en' => 'English',
    'ar' => 'Arabic',
    _ => code.toUpperCase(),
  };
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class _FactsCard extends StatelessWidget {
  const _FactsCard({required this.title, required this.facts});
  final String title;
  final List<(String, Object?)> facts;

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final (label, value) in facts)
        if (value is String && value.trim().isNotEmpty) (label, value),
    ];
    if (visible.isEmpty) return const SizedBox.shrink();
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return _DetailsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: ShehnatSpace.space1),
            child: ShehnatSectionHeader(title: title),
          ),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: ShehnatSpace.space1,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: ShehnatSpace.space2,
                  runSpacing: 2,
                  children: [
                    Text(
                      visible[i].$1,
                      style: text.bodySmall?.copyWith(color: t.inkMuted),
                    ),
                    Text(
                      visible[i].$2,
                      style: text.bodyMedium?.copyWith(color: t.ink),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
