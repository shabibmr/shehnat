import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'email_field.dart';
import 'password_field.dart';
import 'password_reset_form.dart';

/// Email and password sign-in, with password reset in the same place.
class EmailSignInForm extends StatefulWidget {
  const EmailSignInForm({
    super.key,
    required this.locked,
    required this.onClose,
  });

  final bool locked;
  final VoidCallback onClose;

  @override
  State<EmailSignInForm> createState() => _EmailSignInFormState();
}

class _EmailSignInFormState extends State<EmailSignInForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _resetting = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.locked || !_form.currentState!.validate()) return;
    final password = _password.text;
    _password.clear();
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
      AuthEmailSignInRequested(email: _email.text, password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    if (_resetting) {
      return PasswordResetForm(
        email: _email,
        locked: widget.locked,
        onBack: () => setState(() => _resetting = false),
      );
    }
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatSectionHeader(title: copy.signInWithEmail),
            const SizedBox(height: ShehnatSpace.space2),
            EmailField(
              key: const Key('sign-in-email'),
              controller: _email,
              enabled: !widget.locked,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            PasswordField(
              key: const Key('sign-in-password'),
              controller: _password,
              label: copy.password,
              enabled: !widget.locked,
              validator: (value) =>
                  value == null || value.isEmpty ? copy.enterYourPassword : null,
              onSubmitted: _submit,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            ScreenButton(
              label: copy.signIn,
              onPressed: widget.locked ? null : _submit,
            ),
            ScreenButton(
              label: copy.forgotPassword,
              variant: ShehnatButtonVariant.secondary,
              onPressed: widget.locked
                  ? null
                  : () {
                      _password.clear();
                      setState(() => _resetting = true);
                    },
            ),
            ScreenButton(
              label: copy.otherSignInOptions,
              variant: ShehnatButtonVariant.secondary,
              onPressed: widget.locked ? null : widget.onClose,
            ),
          ],
        ),
      ),
    );
  }
}
