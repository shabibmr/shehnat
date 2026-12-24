import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'email_field.dart';

/// Requests a reset email. The outcome is worded the same for every address.
class PasswordResetForm extends StatelessWidget {
  const PasswordResetForm({
    super.key,
    required this.email,
    required this.locked,
    required this.onBack,
  });

  final TextEditingController email;
  final bool locked;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final sent = context.watch<AuthBloc>().state is AuthPasswordResetSent;
    return Form(
      child: Builder(
        builder: (context) {
          void submit() {
            if (locked || !Form.of(context).validate()) return;
            FocusScope.of(context).unfocus();
            context.read<AuthBloc>().add(
              AuthPasswordResetRequested(email.text),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatSectionHeader(title: copy.resetPassword),
              Text(copy.resetPasswordGuide),
              const SizedBox(height: ShehnatSpace.space2),
              EmailField(
                key: const Key('reset-email'),
                controller: email,
                enabled: !locked,
                textInputAction: TextInputAction.done,
                onSubmitted: submit,
              ),
              const SizedBox(height: ShehnatSpace.space2),
              if (sent) ...[
                InvestorNotice(message: copy.resetLinkSent),
                const SizedBox(height: ShehnatSpace.space2),
              ],
              ScreenButton(
                label: copy.sendResetLink,
                onPressed: locked ? null : submit,
              ),
              ScreenButton(
                label: copy.backToSignIn,
                variant: ShehnatButtonVariant.secondary,
                onPressed: locked ? null : onBack,
              ),
            ],
          );
        },
      ),
    );
  }
}
