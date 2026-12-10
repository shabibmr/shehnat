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
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],
            if (state is AuthFailure) ...[
              Text(state.message, key: const Key('welcome-auth-error')),
              ScreenButton(
                label: 'Retry session',
                onPressed: () => context.read<AuthBloc>().add(
                  const AuthRestoreRequested(),
                ),
              ),
            ],
            ScreenButton(
              label: 'Login',
              onPressed: busy ? null : () => context.push('/login'),
            ),
            ScreenButton(
              label: 'Create account',
              onPressed: busy ? null : () => context.push('/register'),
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
            if (busy) const LinearProgressIndicator(),
            if (context.read<SessionRepository>() is GoogleSessionRepository)
              ScreenButton(label: 'Continue with Google', onPressed: busy ? null : () => context.read<AuthBloc>().add(const AuthGoogleRequested())),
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
                label: 'Continue',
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
  Widget build(BuildContext context) {
    final screen = screenById('REG-01');
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        BlocBuilder<AuthBloc, AuthState>(builder: (context, state) {
          if (state is AuthRegistrationRequired) {
            return const Text('Google identity verified. Complete investor registration before accessing your account. Registration details are not yet available.');
          }
          return const Text('Sign in with Google to check registration eligibility.');
        }),
        ScreenButton(label: 'Continue with Google', onPressed: context.read<SessionRepository>() is GoogleSessionRepository
            ? () => context.read<AuthBloc>().add(const AuthGoogleRequested()) : null),
        ScreenButton(label: 'Cancel registration', onPressed: () {
          context.read<AuthBloc>().add(const AuthSignOutRequested());
          context.go('/welcome');
        }),
      ],
    );
  }
}
