import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

bool _busy(AuthState state) => state is AuthInitial || state is AuthLoading;

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('AUTH-02');
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final busy = _busy(state);
        return ScaffoldPage(
          screenId: screen.id,
          title: screen.title,
          purpose: screen.purpose,
          children: [
            if (busy) ...[
              const InvestorLoading(showLabel:false),
              const SizedBox(height: 16),
            ],
            if (state is AuthFailure) ...[
              Semantics(liveRegion:true,child:Text(state.message, key: const Key('welcome-auth-error'))),
              ScreenButton(
                label: state.logoutPending ? 'Retry sign-out' : 'Retry session',
                onPressed: () => context.read<AuthBloc>().add(
                  state.logoutPending ? const AuthSignOutRequested() : const AuthRestoreRequested(),
                ),
              ),
            ],
            ScreenButton(
              label: InvestorStrings.of(context).login,
              onPressed: busy || (state is AuthFailure && state.logoutPending) ? null : () => context.push('/login'),
            ),
            ScreenButton(
              label: InvestorStrings.of(context).createAccount,
              onPressed: busy || (state is AuthFailure && state.logoutPending) ? null : () => context.push('/register'),
            ),
          ],
        );
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _token = TextEditingController();

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = screenById('AUTH-03');
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) _token.clear();
      },
      builder: (context, state) {
        final busy = _busy(state);
        return ScaffoldPage(
          screenId: screen.id,
          title: screen.title,
          purpose: screen.purpose,
          children: [
            if (busy) const InvestorLoading(showLabel:false),
            if (context.read<SessionRepository>() is GoogleSessionRepository)
              ScreenButton(label: InvestorStrings.of(context).continueWithGoogle, onPressed: busy ? null : () => context.read<AuthBloc>().add(const AuthGoogleRequested())),
            if (devTokenEnabled && context.read<SessionRepository>() is! GoogleSessionRepository) ...[
              const Text('Development sign-in. Use a verified API bearer token.'),
              const SizedBox(height: 12),
              TextField(
                key: const Key('dev-token'),
                controller: _token,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !busy,
                decoration: const InputDecoration(labelText: 'Access token'),
              ),
              const SizedBox(height: 12),
              ScreenButton(
                label: InvestorStrings.of(context).continueAction,
                onPressed: busy ? null : () {
                  context.read<AuthBloc>().add(
                    AuthCredentialSubmitted(_token.text),
                  );
                },
              ),
            ] else if (context.read<SessionRepository>() is! GoogleSessionRepository)
              const Text('Production sign-in is not configured yet.'),
            if (state is AuthFailure)
              Text(
                state.message,
                key: const Key('login-auth-error'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
          ],
        );
      },
    );
  }
}

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, state) {
      final screen = screenById('REG-01');
      final repository = context.read<SessionRepository>();
      return ScaffoldPage(
        screenId: screen.id,
        title: screen.title,
        purpose: screen.purpose,
        children: [
          if (state is AuthRegistrationRequired && repository is InvestorRegistrationRepository)
            _RegistrationForm(key: ValueKey(state.providerUid), state: state)
          else ...[
            const Text('Sign in with Google to check registration eligibility.'),
            if (state is AuthFailure) Text(state.message),
            ScreenButton(label: InvestorStrings.of(context).continueWithGoogle, onPressed: !_busy(state) && repository is GoogleSessionRepository
                ? () => context.read<AuthBloc>().add(const AuthGoogleRequested()) : null),
          ],
          ScreenButton(label: 'Cancel registration', onPressed: _busy(state) || (state is AuthRegistrationRequired && state.submitting) ? null : () {
            context.read<AuthBloc>().add(const AuthSignOutRequested());
            context.go('/welcome');
          }),
        ],
      );
    },
  );
}

class _RegistrationForm extends StatefulWidget {
  const _RegistrationForm({super.key, required this.state});
  final AuthRegistrationRequired state;
  @override
  State<_RegistrationForm> createState() => _RegistrationFormState();
}

class _RegistrationFormState extends State<_RegistrationForm> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _display = TextEditingController();
  @override
  void dispose() {
    _first.dispose();
    _display.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final busy = widget.state.submitting;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Google identity verified. Create your investor profile. Identity verification and legal consent will be required before investment.'),
        const SizedBox(height: 16),
        TextFormField(controller: _first, enabled: !busy, maxLength: 100,
          decoration: const InputDecoration(labelText: 'First name'),
          validator: (value) => value == null || value.trim().isEmpty ? 'Enter your first name' : null),
        TextFormField(controller: _display, enabled: !busy, maxLength: 200,
          decoration: const InputDecoration(labelText: 'Display name'),
          validator: (value) => value == null || value.trim().isEmpty ? 'Enter your display name' : null),
        if (busy) const InvestorLoading(showLabel:false),
        if (widget.state.error != null) Semantics(liveRegion:true,child:Text(widget.state.error!, key: const Key('registration-error'))),
        ScreenButton(label: 'Create investor account', onPressed: busy ? null : () {
          if (_form.currentState!.validate()) {
            context.read<AuthBloc>().add(AuthRegistrationSubmitted(firstName: _first.text, displayName: _display.text));
          }
        }),
      ]),
    );
  }
}
