import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/session/session.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('AUTH-02');
    final restoring = context.select((SessionBloc bloc) => bloc.state.restoring);
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        if (restoring) const LinearProgressIndicator(),
        if (restoring) const SizedBox(height: 16),
        ScreenButton(label: 'Login', onPressed: () => context.push('/login')),
        ScreenButton(
          label: 'Create account',
          onPressed: () => context.push('/register'),
        ),
      ],
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _token = TextEditingController();

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  void _submit() => context.read<SessionBloc>().add(SessionDebugSignInRequested(_token.text));

  @override
  Widget build(BuildContext context) {
    final screen = screenById('AUTH-03');
    final text = Theme.of(context).textTheme;
    final session = context.watch<SessionBloc>().state;
    return ScaffoldPage(
      screenId: screen.id,
      title: screen.title,
      purpose: screen.purpose,
      children: [
        if (devTokenEnabled) ...[
          Text(
            'Paste a bearer token from the API. This field is hidden in release builds.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('dev-token'),
            controller: _token,
            decoration: const InputDecoration(labelText: 'Access token'),
          ),
          const SizedBox(height: 12),
          ScreenButton(
            label: 'Continue',
            onPressed: _submit,
          ),
        ],
        if (session is SessionFailure)
          Text(
            'Unable to complete sign-in.',
            style: text.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
      ],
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
      children: const [
        Text(
          'POST /api/v1/auth/register needs a verified OIDC access token, a first name and a display name. The provider is not selected yet.',
        ),
      ],
    );
  }
}
