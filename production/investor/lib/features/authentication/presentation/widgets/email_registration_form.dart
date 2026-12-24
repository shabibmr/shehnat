import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'email_field.dart';
import 'password_field.dart';

/// Creates a login with email and password. The provider sets the password
/// rules, so only an empty or mismatched password is refused here.
class EmailRegistrationForm extends StatefulWidget {
  const EmailRegistrationForm({super.key, required this.locked});

  final bool locked;

  @override
  State<EmailRegistrationForm> createState() => _EmailRegistrationFormState();
}

class _EmailRegistrationFormState extends State<EmailRegistrationForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.locked || !_form.currentState!.validate()) return;
    final password = _password.text;
    _password.clear();
    _confirmation.clear();
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
      AuthEmailRegistrationRequested(email: _email.text, password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatSectionHeader(title: copy.createAccountWithEmail),
            const SizedBox(height: ShehnatSpace.space2),
            EmailField(
              key: const Key('register-email'),
              controller: _email,
              enabled: !widget.locked,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            PasswordField(
              key: const Key('register-password'),
              controller: _password,
              label: copy.password,
              enabled: !widget.locked,
              newPassword: true,
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  value == null || value.isEmpty ? copy.chooseAPassword : null,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            PasswordField(
              key: const Key('register-password-confirmation'),
              controller: _confirmation,
              label: copy.confirmPassword,
              enabled: !widget.locked,
              newPassword: true,
              validator: (value) =>
                  value == _password.text ? null : copy.passwordsDoNotMatch,
              onSubmitted: _submit,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            ScreenButton(
              label: copy.createAccountWithEmail,
              onPressed: widget.locked ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
