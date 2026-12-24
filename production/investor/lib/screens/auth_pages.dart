import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/widgets/email_confirmation_panel.dart';
import 'package:shehnat_investor/features/authentication/presentation/widgets/email_registration_form.dart';
import 'package:shehnat_investor/features/authentication/presentation/widgets/email_sign_in_form.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/login_svg_logo.dart';

bool _locked(AuthState state) {
  if (state is AuthRegistrationRequired) return state.submitting;
  if (state is AuthEmailConfirmationRequired) return state.submitting;
  if (state is AuthFailure) return state.logoutPending;
  return state is AuthInitial || state is AuthLoading;
}

/// Entry visibility is a repository capability, not authorization.
class AuthEntryCapabilities {
  const AuthEntryCapabilities({required this.google,required this.registration,required this.development,this.email=false});
  factory AuthEntryCapabilities.forRepository(SessionRepository repository,{required bool allowDevelopment}) {
    final provider=repository is GoogleSessionRepository;
    return AuthEntryCapabilities(google:provider,
      email:repository is EmailSessionRepository,
      registration:repository is InvestorRegistrationRepository,
      development:allowDevelopment&&!provider&&repository is! UnconfiguredSessionRepository);
  }
  final bool google,email,registration,development;
}

class _SessionNotice extends StatelessWidget {
  const _SessionNotice(this.state,this.errorKey,
    {this.allowSessionRetry = true});
  final AuthState state;
  final String errorKey;
  final bool allowSessionRetry;
  @override
  Widget build(BuildContext context) {
    final copy=InvestorStrings.of(context);
    final current=state;
    if(current is AuthFailure) {
      return ShehnatPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Semantics(liveRegion:true,child:Text(current.message,key:Key(errorKey))),
        if (current.logoutPending || allowSessionRetry)
          ScreenButton(label:current.logoutPending?copy.retrySignOut:copy.retrySession,
          onPressed:()=>context.read<AuthBloc>().add(current.logoutPending
            ?const AuthSignOutRequested():const AuthRestoreRequested())),
      ]));
    }
    if(_locked(current)) {
      return Semantics(liveRegion:true,child:Column(children:[
        const InvestorLoading(showLabel:false),Text(copy.authWorking),
      ]));
    }
    return const SizedBox.shrink();
  }
}

/// Viewport-filling authentication with natural scrolling for short windows,
/// keyboards, and accessibility text sizes.
class _AuthViewport extends StatelessWidget {
  const _AuthViewport({required this.screenId, required this.introduction,
    required this.actions, this.minimalLogin = false,
    this.fitEntry = true});
  final String screenId;
  final Widget introduction, actions;
  final bool minimalLogin, fitEntry;

  @override
  Widget build(BuildContext context) => minimalLogin
      ? _LoginReferenceViewport(
          screenId: screenId,
          introduction: introduction,
          actions: actions,
          fitEntry: fitEntry,
        )
      : Scaffold(
    key: Key('screen-$screenId'),
    body: SafeArea(child: LayoutBuilder(builder: (context, bounds) {
      const padding = 16.0;
      final minimum = bounds.maxHeight > padding * 2
          ? bounds.maxHeight - padding * 2 : 0.0;
      return SingleChildScrollView(
        padding: const EdgeInsets.all(padding),
        child: Center(child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 480, minHeight: minimum),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: ShehnatLogo(width: 160)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: introduction,
              ),
              actions,
            ],
          ),
        )),
      );
    })),
  );
}

/// Login-only composition matching the supplied mobile reference. The
/// shared logo is the unchanged original brand PNG, and the ship is a crop
/// of the approved reference. Natural scrolling preserves access to controls
/// on short viewports, with large text and while the keyboard is visible.
class _LoginReferenceViewport extends StatelessWidget {
  const _LoginReferenceViewport({
    required this.screenId,
    required this.introduction,
    required this.actions,
    required this.fitEntry,
  });

  final String screenId;
  final Widget introduction, actions;

  /// False while a form is open: the switch back to natural height when the
  /// keyboard appears would otherwise rebuild the form and lose its input.
  final bool fitEntry;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    final tokens = ShehnatTokens.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // Only the settled provider-entry screen needs the single-viewport fit.
    // Loading/error notices, debug credentials and the keyboard keep their
    // existing natural-height scrolling rather than imposing a height limit.
    final fitEntry = this.fitEntry &&
        context.watch<AuthBloc>().state is AuthSignedOut &&
        context.read<SessionRepository>() is GoogleSessionRepository &&
        MediaQuery.viewInsetsOf(context).bottom == 0;
    return Scaffold(
      key: Key('screen-$screenId'),
      backgroundColor: light ? tokens.surface : tokens.bg,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            key: const Key('login-reference-scroll'),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 480,
                  minHeight: bounds.maxHeight,
                ),
                child: LayoutBuilder(
                  builder: (context, content) {
                    final width = content.maxWidth;
                    final gutter = width * 0.07;
                    // Keep the original spacing on tall screens, and reduce
                    // only decorative whitespace on compact viewports.
                    final room = ((bounds.maxHeight - 520) / 240)
                        .clamp(0.0, 1.0)
                        .toDouble();
                    final footerHeight = (width * 0.255 * (0.48 + 0.52 * room))
                        .clamp(bottomInset + 8, double.infinity)
                        .toDouble();
                    final artwork = SizedBox(
                      width: width,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 16),
                          // Use the attached SVG's original vector geometry.
                          // Keep the login-only logo's existing layout extent.
                          const LoginSvgLogo(),
                          const SizedBox(height: 4),
                          Image.asset(
                            'assets/brand/login-ship.webp',
                            key: const Key('login-reference-ship'),
                            width: width,
                            height: width * 0.445,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ],
                      ),
                    );
                    final body = Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (fitEntry)
                          // IntrinsicHeight measures the actual text and
                          // buttons before assigning the remaining height to
                          // artwork. The fixed intrinsic minimum keeps the
                          // logo/ship visible even when accessibility text
                          // requires scrolling. Only artwork is scaled.
                          Expanded(
                            child: SizedBox(
                              height: 112,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: artwork,
                              ),
                            ),
                          )
                        else
                          artwork,
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            gutter,
                            8 + 12 * room,
                            gutter,
                            8 + 16 * room,
                          ),
                          child: introduction,
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: gutter),
                          child: actions,
                        ),
                        Padding(
                          padding: EdgeInsets.only(top: 8 + 16 * room),
                          child: ExcludeSemantics(
                            child: SizedBox(
                              key: const Key('login-reference-footer'),
                              height: footerHeight,
                              child: CustomPaint(
                                painter: _LoginFooterWaves(
                                  MediaQuery.sizeOf(context).width,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                    // The enclosing minimum height anchors the footer to
                    // the bottom when everything fits. IntrinsicHeight can
                    // grow beyond that minimum when text/controls need
                    // more room, preserving natural scrolling without
                    // shrinking text or reducing touch targets.
                    return fitEntry ? IntrinsicHeight(child: body) : body;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Decorative vector paths confined to the login footer; no hit targets or
/// text are painted. The three layers follow the reference's rising gold
/// sweep and green foreground, with a softer mint wave behind.
class _LoginFooterWaves extends CustomPainter {
  const _LoginFooterWaves(this.screenWidth);

  final double screenWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate((size.width - screenWidth) / 2, 0);
    canvas.scale(screenWidth / 400, size.height / 102);
    const rect = Rect.fromLTWH(0, 0, 400, 102);
    final mint = Path()
      ..moveTo(0, 20)
      ..cubicTo(68, 33, 108, 80, 153, 72)
      ..cubicTo(204, 67, 258, 44, 297, 53)
      ..lineTo(400, 47)
      ..lineTo(400, 102)
      ..lineTo(0, 102)
      ..close();
    canvas.drawPath(
      mint,
      Paint()..color = const Color(0xFFC5E6D4),
    );
    final gold = Path()
      ..moveTo(125, 102)
      ..cubicTo(224, 100, 306, 0, 400, 0)
      ..lineTo(400, 102)
      ..close();
    canvas.drawPath(
      gold,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF5D570), Color(0xFFBD9E41)],
        ).createShader(rect),
    );
    final green = Path()
      ..moveTo(0, 62)
      ..cubicTo(55, 39, 108, 79, 153, 74)
      ..cubicTo(204, 76, 241, 46, 268, 53)
      ..cubicTo(318, 40, 352, 24, 400, 34)
      ..lineTo(400, 102)
      ..lineTo(0, 102)
      ..close();
    canvas.drawPath(
      green,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4BA781), Color(0xFF06503A)],
        ).createShader(rect),
    );
    final accent = Path()
      ..moveTo(132, 102)
      ..cubicTo(231, 92, 286, 35, 327, 39);
    canvas.drawPath(
      accent,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0xFFF1CE58),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LoginFooterWaves oldDelegate) =>
      oldDelegate.screenWidth != screenWidth;
}

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  bool _emailOpen = false;

  @override
  Widget build(BuildContext context) {
    final copy=InvestorStrings.of(context);
    final state=context.watch<AuthBloc>().state;
    final methods=AuthEntryCapabilities.forRepository(context.read<SessionRepository>(),allowDevelopment:devTokenEnabled);
    final locked=_locked(state);
    final text = Theme.of(context).textTheme;
    return _AuthViewport(
      screenId: 'AUTH-02',
      introduction: Column(children: [
        const ShehnatIllustration(ShehnatArt.shipment, size: 112),
        Text('${copy.heroLead}${copy.heroAccent}${copy.heroTail}',
          textAlign: TextAlign.center, style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(copy.heroSubtitle, textAlign: TextAlign.center, style: text.bodyMedium),
        const SizedBox(height: 8),
        for (final step in [
          (ShehnatArt.addFunds, copy.stepFund, copy.stepFundCaption),
          (ShehnatArt.shipment, copy.stepShip, copy.stepShipCaption),
          (ShehnatArt.portfolio, copy.stepEarn, copy.stepEarnCaption),
        ])
          Row(children: [
            ShehnatIllustration(step.$1, size: 40),
            const SizedBox(width: 8),
            Expanded(child: Text.rich(TextSpan(children: [
              TextSpan(text: step.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
              const TextSpan(text: ' — '),
              TextSpan(text: step.$3),
            ]), style: text.bodyMedium)),
          ]),
        const SizedBox(height: 6),
        Text(copy.welcomeRisk, key: const Key('welcome-capital-risk'),
          textAlign: TextAlign.center, style: text.bodySmall),
      ]),
      actions: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ShehnatSectionHeader(title: copy.welcomeTitle),
        Text(copy.secureSignIn, style: text.bodySmall),
        const SizedBox(height: 8),
        _SessionNotice(state, 'welcome-auth-error', allowSessionRetry: false),
        if (state is AuthEmailConfirmationRequired)
          EmailConfirmationPanel(state: state)
        else if (_emailOpen)
          EmailSignInForm(locked: locked, onClose: () => setState(() => _emailOpen = false))
        else ...[
        if (methods.google) ScreenButton(label: copy.continueWithGoogle,
          onPressed: locked ? null : () => context.read<AuthBloc>().add(const AuthGoogleRequested())),
        if (methods.email) ScreenButton(label: copy.signInWithEmail,
          variant: ShehnatButtonVariant.secondary,
          onPressed: locked ? null : () => setState(() => _emailOpen = true)),
        if (methods.development) ScreenButton(label: copy.authDevelopmentEntry,
          onPressed: locked ? null : () => context.push('/login')),
        if (methods.registration) ScreenButton(label: copy.createAnAccount,
          variant: ShehnatButtonVariant.secondary,
          onPressed: locked ? null : () => context.push('/register')),
        if (!methods.google && !methods.development)
          ShehnatCallout(message: copy.authUnavailable),
        ],
        Text(copy.welcomeTerms, textAlign: TextAlign.center, style: text.bodySmall),
      ]),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _credential = TextEditingController();
  bool _emailOpen = false;

  @override
  void dispose() {
    _credential.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuthBloc>().state;
    final copy = InvestorStrings.of(context);
    final methods = AuthEntryCapabilities.forRepository(
      context.read<SessionRepository>(),
      allowDevelopment: devTokenEnabled,
    );
    final locked = _locked(state);
    final text = Theme.of(context).textTheme;
    final narrow = MediaQuery.sizeOf(context).width < 350;
    return _AuthViewport(
      screenId: 'AUTH-03',
      minimalLogin: true,
      fitEntry: !_emailOpen,
      introduction: Column(
        children: [
          Semantics(
            header: true,
            child: Text(
              methods.google
                  ? copy.loginReferenceTitle
                  : copy.screenTitle('AUTH-03'),
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(
                fontSize: narrow ? 24 : 28,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: ShehnatTokens.of(context).accentText,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            methods.development
                ? copy.developmentSignInUseA
                : methods.google
                ? copy.loginReferenceSubtitle
                : copy.authUnavailable,
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(
              fontSize: narrow ? 16 : 17,
              height: 1.3,
              color: ShehnatTokens.of(context).inkMuted,
            ),
          ),
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SessionNotice(state, 'login-auth-error', allowSessionRetry: false),
          if (state is AuthEmailConfirmationRequired)
            EmailConfirmationPanel(state: state)
          else if (_emailOpen)
            EmailSignInForm(
              locked: locked,
              onClose: () => setState(() => _emailOpen = false),
            )
          else ...[
          if (methods.google)
            OutlinedButton(
              key: const Key('login-google'),
              onPressed: locked
                  ? null
                  : () => context.read<AuthBloc>().add(
                      const AuthGoogleRequested(),
                    ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                backgroundColor: ShehnatTokens.of(context).surface,
                foregroundColor: ShehnatTokens.of(context).ink,
                side: BorderSide(
                  color: ShehnatTokens.of(context).lineStrong,
                  width: 1.4,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 28,
                      child: CustomPaint(painter: _GoogleMark()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      copy.signInWithGoogle,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          if (methods.email) ...[
            const SizedBox(height: 12),
            ScreenButton(
              key: const Key('login-email'),
              label: copy.signInWithEmail,
              variant: ShehnatButtonVariant.secondary,
              onPressed: locked
                  ? null
                  : () => setState(() => _emailOpen = true),
            ),
          ],
          if (methods.registration) ...[
            SizedBox(height: methods.email ? 8 : 20),
            FilledButton(
              key: const Key('login-create-account'),
              onPressed: locked ? null : () => context.push('/register'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ExcludeSemantics(
                    child: Icon(Icons.person_add_alt_1_outlined, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      copy.createAccount,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (methods.development) ...[
            TextField(
              key: const Key('dev-token'),
              controller: _credential,
              enabled: !locked,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: copy.accessToken),
            ),
            ScreenButton(
              label: copy.continueLabel,
              onPressed: locked
                  ? null
                  : () {
                      final value = _credential.text;
                      _credential.clear();
                      FocusScope.of(context).unfocus();
                      context.read<AuthBloc>().add(
                        AuthCredentialSubmitted(value),
                      );
                    },
            ),
          ],
          // A provider with registration has exactly the two normal actions.
          // Retain a way out for debug and unavailable-provider states.
          if (!methods.registration)
            ScreenButton(
              label: copy.authReturnToWelcome,
              variant: ShehnatButtonVariant.secondary,
              onPressed: locked ? null : () => context.go('/welcome'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Background-free four-colour Google mark. Vector paths keep the icon sharp
/// at different pixel densities without adding a runtime or asset dependency.
class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    void draw(Path path, int color) {
      canvas.drawPath(path, Paint()..color = Color(color));
    }

    draw(
      Path()
        ..moveTo(46.98, 24.55)
        ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20)
        ..lineTo(24, 20)
        ..lineTo(24, 29.02)
        ..lineTo(36.94, 29.02)
        ..cubicTo(36.36, 31.98, 34.74, 34.5, 32.25, 36.2)
        ..lineTo(32.25, 42.18)
        ..lineTo(39.93, 42.18)
        ..cubicTo(44.43, 38.03, 46.98, 31.92, 46.98, 24.55)
        ..close(),
      0xFF4285F4,
    );
    draw(
      Path()
        ..moveTo(24, 48)
        ..cubicTo(30.48, 48, 35.92, 45.87, 39.9, 42.18)
        ..lineTo(32.22, 36.2)
        ..cubicTo(30.09, 37.62, 27.37, 38.47, 24, 38.47)
        ..cubicTo(17.74, 38.47, 12.43, 34.25, 10.53, 28.56)
        ..lineTo(2.62, 28.56)
        ..lineTo(2.62, 34.71)
        ..cubicTo(6.56, 42.59, 14.67, 48, 24, 48)
        ..close(),
      0xFF34A853,
    );
    draw(
      Path()
        ..moveTo(10.53, 28.56)
        ..cubicTo(10.05, 27.13, 9.77, 25.61, 9.77, 24)
        ..cubicTo(9.77, 22.39, 10.05, 20.87, 10.53, 19.44)
        ..lineTo(10.53, 13.29)
        ..lineTo(2.62, 13.29)
        ..cubicTo(0.98, 16.56, 0, 20.18, 0, 24)
        ..cubicTo(0, 27.82, 0.98, 31.44, 2.62, 34.71)
        ..lineTo(10.53, 28.56)
        ..close(),
      0xFFFBBC05,
    );
    draw(
      Path()
        ..moveTo(24, 9.53)
        ..cubicTo(27.56, 9.53, 30.74, 10.76, 33.26, 13.17)
        ..lineTo(40.2, 6.23)
        ..cubicTo(35.98, 2.31, 30.48, 0, 24, 0)
        ..cubicTo(14.67, 0, 6.56, 5.41, 2.62, 13.29)
        ..lineTo(10.53, 19.44)
        ..cubicTo(12.43, 13.75, 17.74, 9.53, 24, 9.53)
        ..close(),
      0xFFEA4335,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoogleMark oldDelegate) => false;
}

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});
  @override
  Widget build(BuildContext context){
    final state=context.watch<AuthBloc>().state;
    final repo=context.read<SessionRepository>();
    final copy=InvestorStrings.of(context);
    final permitted=repo is InvestorRegistrationRepository;
    return ScaffoldPage(screenId:'REG-01',layout:InvestorPageLayout.authentication,
      illustration:ShehnatArt.documents,title:copy.screenTitle('REG-01'),
      purpose:permitted?copy.screenPurpose('REG-01'):copy.authRegistrationUnavailable,
      children:[
        if(repo is InvestorRegistrationRepository&&state is AuthRegistrationRequired&&repo.currentIdentity==state.providerUid)
          _ProfileRegistration(key:ValueKey(state.providerUid),state:state)
        else if(state is AuthEmailConfirmationRequired)
          EmailConfirmationPanel(state:state)
        else ...[
          _SessionNotice(state,'register-auth-error'),
          if(permitted)ScreenButton(label:copy.continueWithGoogle,onPressed:_locked(state)?null:()=>context.read<AuthBloc>().add(const AuthGoogleRequested())),
          if(repo is EmailSessionRepository)EmailRegistrationForm(locked:_locked(state)),
        ],
        ScreenButton(label:copy.cancelRegistration,variant:ShehnatButtonVariant.secondary,onPressed:_locked(state)?null:(){
          context.read<AuthBloc>().add(const AuthSignOutRequested());
          context.go('/welcome');
        }),
      ]);
  }
}

class _ProfileRegistration extends StatefulWidget {
  const _ProfileRegistration({super.key,required this.state});
  final AuthRegistrationRequired state;
  @override
  State<_ProfileRegistration> createState()=>_ProfileRegistrationState();
}
class _ProfileRegistrationState extends State<_ProfileRegistration>{
  final _form=GlobalKey<FormState>();
  final _name=TextEditingController(),_display=TextEditingController();
  @override
  void dispose(){_name.dispose();_display.dispose();super.dispose();}
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    final busy=widget.state.submitting;
    String? validate(String? value,int limit,String missing){
      final trimmed=value?.trim()??'';
      return trimmed.isEmpty?missing:trimmed.length>limit?copy.enterValidNames:null;
    }
    return Form(key:_form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      ShehnatSectionHeader(title:copy.infoRegistrationIdentity),
      Text(copy.googleIdentityVerifiedCreateYour),
      const SizedBox(height:ShehnatSpace.space2),
      TextFormField(key:const Key('registration-first-name'),controller:_name,enabled:!busy,maxLength:100,
        textInputAction:TextInputAction.next,decoration:InputDecoration(labelText:copy.firstName),
        validator:(value)=>validate(value,100,copy.enterYourFirstName)),
      const SizedBox(height:ShehnatSpace.space2),
      TextFormField(key:const Key('registration-display-name'),controller:_display,enabled:!busy,maxLength:200,
        textInputAction:TextInputAction.done,decoration:InputDecoration(labelText:copy.displayName),
        validator:(value)=>validate(value,200,copy.enterYourDisplayName)),
      const SizedBox(height:ShehnatSpace.space2),
      ShehnatCallout(message:copy.registrationLegalContext),
      const SizedBox(height:ShehnatSpace.space2),
      if(busy)const InvestorLoading(showLabel:false),
      if(widget.state.error case final error?)Semantics(liveRegion:true,child:Text(error,key:const Key('registration-error'))),
      ScreenButton(label:widget.state.error==copy.registrationCouldNotBeConfirmed?copy.registrationCheckOutcome:copy.createInvestorAccount,
        onPressed:busy?null:(){
          final repo=context.read<SessionRepository>();
          final auth=context.read<AuthBloc>();
          if(repo is! InvestorRegistrationRepository||repo.currentIdentity!=widget.state.providerUid||auth.state!=widget.state)return;
          if(!_form.currentState!.validate())return;
          FocusScope.of(context).unfocus();
          auth.add(AuthRegistrationSubmitted(firstName:_name.text,displayName:_display.text));
        }),
    ]));
  }
}
