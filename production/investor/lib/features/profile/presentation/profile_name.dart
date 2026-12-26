import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'bloc/profile_bloc.dart';
import 'bloc/profile_event.dart';
import 'bloc/profile_state.dart';

/// The account's name, with anything the last profile read or save reported.
class ProfileName extends StatelessWidget {
  const ProfileName({super.key});

  @override
  Widget build(BuildContext context) => BlocConsumer<ProfileBloc, ProfileState>(
    listener: (context, state) {
      if (state.saved) {
        context.read<AccessBloc>().add(const AccessRefreshRequested());
      }
    },
    builder: (context, state) {
      final data = state.snapshot;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.busy) const InvestorLoading(showLabel: false),
          if (data != null)
            Text(
              data.party.displayName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          if (state.message != null)
            Semantics(
              liveRegion: true,
              child: Text(state.message!, key: const Key('profile-message')),
            ),
          if (data == null && !state.busy)
            ShehnatButton(
              label: InvestorStrings.of(context).retry,
              variant: ShehnatButtonVariant.secondary,
              onPressed: () => context.read<ProfileBloc>().add(
                const ProfileRefreshRequested(),
              ),
            ),
          const SizedBox(height: ShehnatSpace.space2),
        ],
      );
    },
  );
}
