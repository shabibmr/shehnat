import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/account_session.dart';
import 'bloc/role_selection_bloc.dart';
import 'bloc/role_selection_event.dart';
import 'bloc/role_selection_state.dart';

/// DBR-010 role selection. Mount with the identity generation as key.
class RoleSelectionPanel extends StatelessWidget {
  const RoleSelectionPanel({super.key, required this.actions});
  final AccountSessionActions actions;
  @override
  Widget build(BuildContext context) =>
      BlocProvider(create: (_) => RoleSelectionBloc(actions), child: const _RoleSelectionView());
}

class _RoleSelectionView extends StatelessWidget {
  const _RoleSelectionView();
  @override
  Widget build(BuildContext context) {
    String tr(String en, String ar) => Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
    return BlocBuilder<RoleSelectionBloc, RoleSelectionState>(builder: (context, s) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('Choose how you will use SHEHNAT', 'اختر طريقة استخدامك لشهنات'),
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatPanel(title: tr('Deal Broker', 'وسيط الصفقات'), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('List trade deals, plan shipments and manage funded trades. Requires identity verification (KYC) and independent approval of your trading registration.',
              'أدرج الصفقات التجارية وخطط للشحنات وأدر الصفقات الممولة. يتطلب التحقق من الهوية والموافقة المستقلة على تسجيلك التجاري.')),
          Text(tr('Your existing SHEHNAT identity and any approved KYC are reused. Broker permissions are separate from investor permissions.',
              'تُعاد استخدام هويتك في شهنات وأي تحقق معتمد. صلاحيات الوسيط منفصلة عن صلاحيات المستثمر.')),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatButton(label: tr('Continue as Deal Broker', 'المتابعة كوسيط صفقات'), loading: s.submitting,
              onPressed: s.submitting ? null
                  : () => context.read<RoleSelectionBloc>().add(const RoleSelectionDealBrokerChosen())),
        ])),
        ShehnatPanel(title: tr('Investor', 'مستثمر'), child: Text(tr(
            'Investing is available in the SHEHNAT Investor app with the same sign-in.',
            'الاستثمار متاح في تطبيق شهنات للمستثمرين بنفس تسجيل الدخول.'))),
        if (s.failed) ShehnatCallout(message: tr('Role choice could not be confirmed. Refresh access and try again.',
            'تعذر تأكيد اختيار الدور. حدّث الوصول وحاول مرة أخرى.')),
      ]);
    });
  }
}
