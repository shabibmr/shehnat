import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

bool _locked(AuthState state) {
  if (state is AuthRegistrationRequired) return state.submitting;
  if (state is AuthFailure) return state.logoutPending;
  return state is AuthInitial || state is AuthLoading;
}

/// Entry visibility is a repository capability, not authorization.
class AuthEntryCapabilities {
  const AuthEntryCapabilities({required this.google,required this.registration,required this.development});
  factory AuthEntryCapabilities.forRepository(SessionRepository repository,{required bool allowDevelopment}) {
    final provider=repository is GoogleSessionRepository;
    return AuthEntryCapabilities(google:provider,
      registration:repository is InvestorRegistrationRepository,
      development:allowDevelopment&&!provider&&repository is! UnconfiguredSessionRepository);
  }
  final bool google,registration,development;
}

class _SessionNotice extends StatelessWidget {
  const _SessionNotice(this.state,this.errorKey);
  final AuthState state;
  final String errorKey;
  @override
  Widget build(BuildContext context) {
    final copy=InvestorStrings.of(context);
    final current=state;
    if(current is AuthFailure) {
      return ShehnatPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Semantics(liveRegion:true,child:Text(current.message,key:Key(errorKey))),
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
    required this.actions});
  final String screenId;
  final Widget introduction, actions;

  @override
  Widget build(BuildContext context) => Scaffold(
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

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});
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
        _SessionNotice(state, 'welcome-auth-error'),
        if (methods.google) ScreenButton(label: copy.continueWithGoogle,
          onPressed: locked ? null : () => context.read<AuthBloc>().add(const AuthGoogleRequested())),
        if (methods.development) ScreenButton(label: copy.authDevelopmentEntry,
          onPressed: locked ? null : () => context.push('/login')),
        if (methods.registration) ScreenButton(label: copy.createAnAccount,
          variant: ShehnatButtonVariant.secondary,
          onPressed: locked ? null : () => context.push('/register')),
        if (!methods.google && !methods.development)
          ShehnatCallout(message: copy.authUnavailable),
        Text(copy.welcomeTerms, textAlign: TextAlign.center, style: text.bodySmall),
      ]),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState()=>_LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final _credential=TextEditingController();
  @override
  void dispose(){_credential.dispose();super.dispose();}
  @override
  Widget build(BuildContext context){
    final state=context.watch<AuthBloc>().state;
    final copy=InvestorStrings.of(context);
    final methods=AuthEntryCapabilities.forRepository(context.read<SessionRepository>(),allowDevelopment:devTokenEnabled);
    final locked=_locked(state);
    return _AuthViewport(screenId: 'AUTH-03',
      introduction: Column(children: [
        const ShehnatIllustration(ShehnatArt.verification, size: 136),
        Semantics(header: true, child: Text(copy.screenTitle('AUTH-03'),
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall)),
        const SizedBox(height: 8),
        Text(methods.development ? copy.developmentSignInUseA
          : methods.google ? copy.screenPurpose('AUTH-03') : copy.authUnavailable,
          textAlign: TextAlign.center),
      ]),
      actions: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children:[
        _SessionNotice(state,'login-auth-error'),
        if(methods.google)ScreenButton(label:copy.continueWithGoogle,onPressed:locked?null:()=>context.read<AuthBloc>().add(const AuthGoogleRequested())),
        if(methods.development)...[
          TextField(key:const Key('dev-token'),controller:_credential,enabled:!locked,
            obscureText:true,autocorrect:false,enableSuggestions:false,
            decoration:InputDecoration(labelText:copy.accessToken)),
          ScreenButton(label:copy.continueLabel,onPressed:locked?null:(){
            final value=_credential.text;
            _credential.clear();
            FocusScope.of(context).unfocus();
            context.read<AuthBloc>().add(AuthCredentialSubmitted(value));
          }),
        ],
        ScreenButton(label:copy.authReturnToWelcome,variant:ShehnatButtonVariant.secondary,onPressed:locked?null:()=>context.go('/welcome')),
      ]));
  }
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
        else ...[
          _SessionNotice(state,'register-auth-error'),
          if(permitted)ScreenButton(label:copy.continueWithGoogle,onPressed:_locked(state)?null:()=>context.read<AuthBloc>().add(const AuthGoogleRequested())),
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
