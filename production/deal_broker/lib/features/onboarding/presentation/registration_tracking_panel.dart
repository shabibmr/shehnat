import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/broker_registration.dart';

/// DBR-015: authoritative registration status from own application reads.
class RegistrationTrackingPanel extends StatelessWidget {
  const RegistrationTrackingPanel({super.key, required this.tracking});
  final RegistrationTracking tracking;
  @override
  Widget build(BuildContext context) {
    String tr(String en, String ar) => Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
    final stage = tracking.stage;
    ShehnatStepState step(int index) {
      final at = switch (stage) {
        RegistrationStage.notStarted => -1,
        RegistrationStage.draft || RegistrationStage.returned => 0,
        RegistrationStage.pendingReview || RegistrationStage.underReview || RegistrationStage.rejected => 1,
        RegistrationStage.approvedAwaitingActivation || RegistrationStage.active => 2,
      };
      if (index < at || (index == at && stage == RegistrationStage.active)) return ShehnatStepState.done;
      return index == at ? ShehnatStepState.current : ShehnatStepState.upcoming;
    }
    final message = switch (stage) {
      RegistrationStage.notStarted => tr('Trading registration not started.', 'لم يبدأ التسجيل التجاري.'),
      RegistrationStage.draft => tr('Draft. Complete the details, evidence and agreement, then submit.', 'مسودة. أكمل البيانات والمستندات والاتفاقية ثم أرسل.'),
      RegistrationStage.pendingReview => tr('Submitted. Waiting for independent review.', 'تم الإرسال. بانتظار المراجعة المستقلة.'),
      RegistrationStage.underReview => tr('Under independent review.', 'قيد المراجعة المستقلة.'),
      RegistrationStage.returned => tr('Returned for correction. Update and resubmit.', 'أُعيد للتصحيح. حدّث وأعد الإرسال.'),
      RegistrationStage.rejected => tr('Rejected. This decision is final unless the owner reopens it.', 'مرفوض. القرار نهائي ما لم يُعِد المالك فتحه.'),
      RegistrationStage.approvedAwaitingActivation => tr('Approved. Refresh access to activate your Deal Broker workspace.', 'تمت الموافقة. حدّث الوصول لتفعيل مساحة الوسيط.'),
      RegistrationStage.active => tr('Deal Broker role active.', 'دور وسيط الصفقات مفعل.'),
    };
    return ShehnatPanel(title: tr('Registration status', 'حالة التسجيل'), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
      ShehnatStepper(steps: [
        ShehnatMilestone(title: tr('Details', 'البيانات'), state: step(0)),
        ShehnatMilestone(title: tr('Review', 'المراجعة'), state: step(1)),
        ShehnatMilestone(title: tr('Approved', 'الموافقة'), state: step(2)),
      ]),
      Text(message),
      if (tracking.reason case final String reason) Text(tr('Reason: $reason', 'السبب: $reason')),
      if (tracking.revision case final int revision when revision > 0)
        Text(tr('Submitted revisions: $revision', 'عدد النسخ المرسلة: $revision')),
    ]));
  }
}
