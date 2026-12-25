import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'bloc/profile_bloc.dart';
import 'bloc/profile_event.dart';
import 'bloc/profile_state.dart';

/// Name editing and the recorded identity, closed until tapped.
class PersonalDetails extends StatefulWidget {
  const PersonalDetails({super.key});
  @override
  State<PersonalDetails> createState() => _PersonalDetailsState();
}

class _PersonalDetailsState extends State<PersonalDetails> {
  final _name = TextEditingController();
  Object? _shown;
  bool _help = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<ProfileBloc, ProfileState>(
    builder: (context, state) {
      final data = state.snapshot;
      if (data == null) {
        _shown = null;
        _name.clear();
        return const SizedBox.shrink();
      }
      if (!identical(data, _shown)) {
        _shown = data;
        _name.text = data.party.displayName;
      }
      final copy = InvestorStrings.of(context);
      final identity = data.identity;
      final address = identity['address'];
      final mobile = identity['mobile'];
      // Only what is recorded is listed.
      final facts = <(String, Object?)>[
        (copy.firstName, data.party.firstName),
        (copy.lastName, data.party.lastName),
        (copy.dateOfBirth, identity['dateOfBirth'] is String
                      ? formatDateText(identity['dateOfBirth'] as String)
                      : null),
        (copy.nationalityLabel, data.countryName(identity['nationalityId'])),
        (copy.residenceLabel, data.countryName(identity['residenceId'])),
        (copy.mobile, mobile is Map ? mobile['value'] : null),
        (copy.mobileVerification, mobile is Map && mobile['value'] != null
                      ? (mobile['verified'] == true
                            ? copy.verified
                            : copy.notVerified)
                      : null),
        (copy.address, address is Map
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
                      : null),
        (copy.occupation, identity['occupation']),
        (copy.sourceOfFunds, identity['sourceOfFunds']),
      ];
      return Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            ExpansionTile(
              key: const PageStorageKey('personal-details'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(
                bottom: ShehnatSpace.space2,
              ),
              shape: const Border(),
              collapsedShape: const Border(),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              title: Text(copy.personalDetails),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(
                    tooltip: copy.aboutVerifiedDetails,
                    onPressed: () => setState(() => _help = !_help),
                    icon: const Icon(Icons.help_outline),
                  ),
                ),
                if (_help) Text(copy.verifiedIdentityFieldsAreRead),
                // Without its own key the field reads the tile's saved state
                // as its scroll offset.
                KeyedSubtree(
                  key: const PageStorageKey('profile-name-field'),
                  child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('profile-display-name'),
                        controller: _name,
                        enabled: state.canEdit,
                        maxLength: 200,
                        decoration: InputDecoration(
                          labelText: copy.displayName,
                          counterText: '',
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: state.canEdit
                          ? () => context.read<ProfileBloc>().add(
                              ProfileDisplayNameSaved(_name.text),
                            )
                          : null,
                      child: Text(copy.save),
                    ),
                  ],
                ),
                ),
                const SizedBox(height: ShehnatSpace.space2),
                for (final (label, value) in facts)
                  if (value is String && value.trim().isNotEmpty)
                    MergeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: ShehnatSpace.space1,
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: ShehnatSpace.space2,
                          children: [Text(label), Text(value)],
                        ),
                      ),
                    ),
              ],
            ),
            const Divider(height: 1),
          ],
        ),
      );
    },
  );
}
