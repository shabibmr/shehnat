import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Shown while a password login waits for its email address to be confirmed.
class EmailConfirmationPanel extends StatelessWidget {
  const EmailConfirmationPanel({super.key, required this.state});

  final AuthEmailConfirmationRequired state;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    void send(AuthEvent event) => context.read<AuthBloc>().add(event);
    final busy = state.submitting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatSectionHeader(title: copy.confirmYourEmail),
        Text(copy.confirmYourEmailBody(state.email)),
        const SizedBox(height: ShehnatSpace.space2),
        if (busy) const InvestorLoading(showLabel: false),
        if (state.error ?? state.notice case final message?) ...[
          InvestorNotice(
            key: const Key('confirmation-message'),
            message: message,
            tone: state.error == null
                ? ShehnatCalloutTone.info
                : ShehnatCalloutTone.attention,
          ),
          const SizedBox(height: ShehnatSpace.space2),
        ],
        ScreenButton(
          label: copy.iConfirmedMyEmail,
          onPressed: busy
              ? null
              : () => send(const AuthEmailConfirmationChecked()),
        ),
        ScreenButton(
          label: copy.resendConfirmation,
          variant: ShehnatButtonVariant.secondary,
          onPressed: busy
              ? null
              : () => send(const AuthEmailConfirmationResent()),
        ),
        ScreenButton(
          label: copy.useAnotherAccount,
          variant: ShehnatButtonVariant.secondary,
          onPressed: busy ? null : () => send(const AuthSignOutRequested()),
        ),
      ],
    );
  }
}
