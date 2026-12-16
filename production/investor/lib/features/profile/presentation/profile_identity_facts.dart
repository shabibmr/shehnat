import 'package:shehnat_investor/l10n/experience_copy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import '../data/profile_repository.dart';

/// Local, reversible display privacy. Does not update verified identity,
/// permissions, profile version or any server-side preference.
class ProfileIdentityFacts extends StatefulWidget {
  const ProfileIdentityFacts({super.key, required this.snapshot});
  final ProfileSnapshot snapshot;

  @override
  State<ProfileIdentityFacts> createState() => _ProfileIdentityFactsState();
}

class _ProfileIdentityFactsState extends State<ProfileIdentityFacts> {
  bool _hidden = false;

  Widget _detail(String label, Object? value) => ShehnatFact(
    '$label: ${value is String && value.trim().isNotEmpty ? value : ExperienceCopy.notProvided}',
    separator: ': ',
  );

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final data = widget.snapshot;
    final identity = data.identity;
    final address = identity['address'];
    final mobile = identity['mobile'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const InvestorDimensionArt(InvestorDimension.privacy, size: 40),
            const SizedBox(width: 8),
            Expanded(child: Text(copy.verifiedIdentityFieldsAreRead)),
          ],
        ),
        TextButton(
          key: const Key('profile-identity-privacy'),
          onPressed: () => setState(() => _hidden = !_hidden),
          child: Text(_hidden ? ExperienceCopy.showIdentity : ExperienceCopy.hideIdentity),
        ),
        if (_hidden)
          const Text(ExperienceCopy.identityHidden)
        else
          ShehnatDataGrid(maxColumns: 2, children: [
            _detail(copy.firstName, data.party.firstName),
            _detail(copy.lastName, data.party.lastName),
            _detail(copy.dateOfBirth, identity['dateOfBirth']),
            _detail(copy.nationalityLabel, data.countryName(identity['nationalityId'])),
            _detail(copy.residenceLabel, data.countryName(identity['residenceId'])),
            _detail(copy.mobile, mobile is Map ? mobile['value'] : null),
            _detail(copy.mobileVerification, mobile is Map && mobile['verified'] == true
                ? copy.verified : copy.notVerified),
            _detail(copy.address, address is Map
                ? [address['line1'], address['line2'], address['city'],
                    address['region'], address['postalCode']]
                    .whereType<String>().where((s) => s.isNotEmpty).join(', ')
                : null),
            _detail(copy.occupation, identity['occupation']),
            _detail(copy.sourceOfFunds, identity['sourceOfFunds']),
          ]),
      ],
    );
  }
}
