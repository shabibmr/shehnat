import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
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
import 'package:shehnat_investor/theme/shehnat_theme.dart';

bool _busy(AuthState state) => state is AuthInitial || state is AuthLoading;

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = screenById('AUTH-02');
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final busy = _busy(state);
        final signOutPending = state is AuthFailure && state.logoutPending;
        final text = Theme.of(context).textTheme;
        final strings = InvestorStrings.of(context);
        final repository = context.read<SessionRepository>();
        return Scaffold(
          key: Key('screen-${screen.id}'),
          backgroundColor: ShehnatTokens.of(context).bg,
          body: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _WelcomeHero(text: text),
                      Expanded(
                        child: Container(
                          decoration: const BoxDecoration(
                            color: ShehnatColors.ivory,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(ShehnatRadius.panel),
                            ),
                          ),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            24,
                            28,
                            24,
                            20,
                          ),
                          child: SafeArea(
                            top: false,
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 480,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        strings.welcomeTitle,
                                        style: text.headlineSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: ShehnatColors.charcoal,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      strings.welcomeSubtitle,
                                      style: text.bodyMedium?.copyWith(
                                        color: ShehnatColors.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    const _HowItWorks(),
                                    const Spacer(),
                                    const SizedBox(height: 24),
                                    if (busy) ...[
                                      const InvestorLoading(showLabel: false),
                                      const SizedBox(height: 16),
                                    ],
                                    if (state is AuthFailure) ...[
                                      Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          state.message,
                                          key: const Key('welcome-auth-error'),
                                          style: text.bodyMedium?.copyWith(
                                            color: ShehnatColors.danger,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      _PrimaryButton(
                                        label: state.logoutPending
                                            ? strings.retrySignOut
                                            : strings.retrySession,
                                        onPressed: () =>
                                            context.read<AuthBloc>().add(
                                              state.logoutPending
                                                  ? const AuthSignOutRequested()
                                                  : const AuthRestoreRequested(),
                                            ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    _GoogleButton(
                                      onPressed: busy || signOutPending
                                          ? null
                                          : () =>
                                                repository
                                                    is GoogleSessionRepository
                                                ? context.read<AuthBloc>().add(
                                                    const AuthGoogleRequested(),
                                                  )
                                                : context.push('/login'),
                                    ),
                                    const _OrDivider(),
                                    _PrimaryButton(
                                      label: strings.createAnAccount,
                                      onPressed: busy || signOutPending
                                          ? null
                                          : () => context.push('/register'),
                                    ),
                                    if (context.read<DemoEntry?>() case final demo?) ...[
                                      const SizedBox(height: 8),
                                      TextButton(
                                        key: const Key('try-demo'),
                                        onPressed: busy || signOutPending ? null : demo.enter,
                                        child: Text(strings.tryTheDemo),
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    Text(
                                      strings.welcomeTerms,
                                      textAlign: TextAlign.center,
                                      style: text.bodySmall?.copyWith(
                                        color: ShehnatColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({required this.text});
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final tokens = ShehnatTokens.of(context);
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 24, 24, 16),
            child: Column(
              children: [
                Wrap(
                  spacing: ShehnatSpace.space1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 16, color: tokens.primary),
                    Text(strings.secureSignIn, style: text.bodySmall),
                  ],
                ),
                const SizedBox(height: ShehnatSpace.space2),
                const ShehnatLogo(width: 160),
                const SizedBox(height: ShehnatSpace.space2),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: strings.heroLead),
                      TextSpan(
                        text: strings.heroAccent,
                        style: TextStyle(color: tokens.primary),
                      ),
                      TextSpan(text: strings.heroTail),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: text.headlineSmall,
                ),
                const SizedBox(height: ShehnatSpace.space1),
                Text(
                  strings.heroSubtitle,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: tokens.inkMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final steps = [
      (Icons.inventory_2_outlined, strings.stepFund, strings.stepFundCaption, false),
      (
        Icons.directions_boat_outlined,
        strings.stepShip,
        strings.stepShipCaption,
        false,
      ),
      (Icons.eco_outlined, strings.stepEarn, strings.stepEarnCaption, true),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ShehnatColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (icon, title, caption, _) in steps)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ShehnatColors.sage,
                    ),
                    child: Icon(
                      icon,
                      size: 26,
                      color: ShehnatColors.emerald,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ShehnatColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: ShehnatColors.muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ShehnatButton(
    label: InvestorStrings.of(context).continueWithGoogle,
    onPressed: onPressed,
    variant: ShehnatButtonVariant.secondary,
  );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      ShehnatButton(label: label, onPressed: onPressed);
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: [
        const Expanded(child: Divider(color: ShehnatColors.border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            InvestorStrings.of(context).orDivider,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ShehnatColors.muted),
          ),
        ),
        const Expanded(child: Divider(color: ShehnatColors.border)),
      ],
    ),
  );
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
          title: InvestorStrings.of(context).screenTitle(screen.id),
          purpose: InvestorStrings.of(context).screenPurpose(screen.id),
          children: [
            if (busy) InvestorLoading(showLabel:false),
            if (context.read<SessionRepository>() is GoogleSessionRepository)
              ScreenButton(label: InvestorStrings.of(context).continueWithGoogle, onPressed: busy ? null : () => context.read<AuthBloc>().add(AuthGoogleRequested())),
            if (devTokenEnabled && context.read<SessionRepository>() is! GoogleSessionRepository) ...[
              Text(InvestorStrings.of(context).developmentSignInUseA),
              SizedBox(height: 12),
              TextField(
                key: Key('dev-token'),
                controller: _token,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !busy,
                decoration: InputDecoration(labelText: InvestorStrings.of(context).accessToken),
              ),
              SizedBox(height: 12),
              ScreenButton(
                label: InvestorStrings.of(context).continueLabel,
                onPressed: busy ? null : () {
                  context.read<AuthBloc>().add(
                    AuthCredentialSubmitted(_token.text),
                  );
                },
              ),
            ] else if (context.read<SessionRepository>() is! GoogleSessionRepository)
              Text(InvestorStrings.of(context).productionSignInIsNot),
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
        title: InvestorStrings.of(context).screenTitle(screen.id),
        purpose: InvestorStrings.of(context).screenPurpose(screen.id),
        children: [
          if (state is AuthRegistrationRequired && repository is InvestorRegistrationRepository)
            _RegistrationForm(key: ValueKey(state.providerUid), state: state)
          else ...[
            Text(InvestorStrings.of(context).signInWithGoogleTo),
            if (state is AuthFailure) Text(state.message),
            ScreenButton(label: InvestorStrings.of(context).continueWithGoogle, onPressed: !_busy(state) && repository is GoogleSessionRepository
                ? () => context.read<AuthBloc>().add(const AuthGoogleRequested()) : null),
          ],
          ScreenButton(label: InvestorStrings.of(context).cancelRegistration, onPressed: _busy(state) || (state is AuthRegistrationRequired && state.submitting) ? null : () {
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
        Text(InvestorStrings.of(context).googleIdentityVerifiedCreateYour),
        const SizedBox(height: 16),
        TextFormField(controller: _first, enabled: !busy, maxLength: 100,
          decoration: InputDecoration(labelText: InvestorStrings.of(context).firstName),
          validator: (value) => value == null || value.trim().isEmpty ? InvestorStrings.of(context).enterYourFirstName : null),
        TextFormField(controller: _display, enabled: !busy, maxLength: 200,
          decoration: InputDecoration(labelText: InvestorStrings.of(context).displayName),
          validator: (value) => value == null || value.trim().isEmpty ? InvestorStrings.of(context).enterYourDisplayName : null),
        if (busy) const InvestorLoading(showLabel:false),
        if (widget.state.error != null) Semantics(liveRegion:true,child:Text(widget.state.error!, key: const Key('registration-error'))),
        ScreenButton(label: InvestorStrings.of(context).createInvestorAccount, onPressed: busy ? null : () {
          if (_form.currentState!.validate()) {
            context.read<AuthBloc>().add(AuthRegistrationSubmitted(firstName: _first.text, displayName: _display.text));
          }
        }),
      ]),
    );
  }
}
