import 'dart:typed_data';
import '../../domain/broker_registration.dart';
import '../../domain/registration.dart';
sealed class OnboardingEvent {const OnboardingEvent();}
final class OnboardingLoad extends OnboardingEvent {const OnboardingLoad();}
final class OnboardingCreate extends OnboardingEvent {const OnboardingCreate(this.type);final String type;}
final class OnboardingUpload extends OnboardingEvent {const OnboardingUpload(this.type,this.filename,this.bytes);final String type,filename;final Uint8List bytes;}
final class OnboardingRecover extends OnboardingEvent {const OnboardingRecover(this.versionId);final String versionId;}
final class OnboardingConsent extends OnboardingEvent {const OnboardingConsent(this.id,this.accepted);final String id;final bool accepted;}
final class OnboardingSubmitIdentity extends OnboardingEvent {const OnboardingSubmitIdentity(this.draft);final IdentityDraft draft;}
final class OnboardingSubmitTrader extends OnboardingEvent {const OnboardingSubmitTrader(this.draft,this.acknowledged,{this.type=TraderType.individual});final BrokerRegistrationDraft draft;final bool acknowledged;final TraderType type;}
/// DBR-014/015: accept the currently effective Deal Broker agreement revision.
final class OnboardingAcceptAgreement extends OnboardingEvent {const OnboardingAcceptAgreement();}
/// DB-011: save permitted trading form progress on this device.
final class OnboardingSaveProgress extends OnboardingEvent {const OnboardingSaveProgress(this.progress);final RegistrationProgress progress;}
