import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/account_access.dart';
import '../domain/account_session.dart';
import 'bloc/account_entry_bloc.dart';
import 'bloc/account_entry_event.dart';
import 'bloc/account_entry_state.dart';

enum AccountEntryMode { signIn, createAccount }

/// Mount with the identity generation as key so no form survives an account change.
class AccountEntryPanel extends StatelessWidget {
  const AccountEntryPanel({super.key, required this.actions, required this.mode});
  final AccountSessionActions actions;
  final AccountEntryMode mode;
  @override
  Widget build(BuildContext context) => BlocProvider(
      create: (_) => AccountEntryBloc(actions), child: _AccountEntryForm(mode: mode));
}

class _AccountEntryForm extends StatefulWidget {
  const _AccountEntryForm({required this.mode});
  final AccountEntryMode mode;
  @override
  State<_AccountEntryForm> createState() => _AccountEntryFormState();
}

class _AccountEntryFormState extends State<_AccountEntryForm> {
  final first = TextEditingController(), display = TextEditingController();
  String tr(String en, String ar) => Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  @override
  void dispose() { first.dispose(); display.dispose(); super.dispose(); }

  String? nameMessage(AccountNameError? error) => switch (error) {
        null => null,
        AccountNameError.firstNameRequired => tr('Enter your first name.', 'أدخل اسمك الأول.'),
        AccountNameError.firstNameTooLong => tr('First name must be 100 characters or fewer.', 'يجب ألا يتجاوز الاسم الأول 100 حرف.'),
        AccountNameError.displayNameRequired => tr('Enter a display name.', 'أدخل اسم العرض.'),
        AccountNameError.displayNameTooLong => tr('Display name must be 200 characters or fewer.', 'يجب ألا يتجاوز اسم العرض 200 حرف.'),
      };

  @override
  Widget build(BuildContext context) => BlocBuilder<AccountEntryBloc, AccountEntryState>(builder: (context, s) {
    final bloc = context.read<AccountEntryBloc>();
    final busy = s.submitting;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.mode == AccountEntryMode.signIn) ...[
        Text(tr('Sign in with the Google account you use for SHEHNAT. One SHEHNAT identity is shared across apps; Deal Broker access is approved separately.',
            'سجّل الدخول بحساب Google الذي تستخدمه في شهنات. هوية شهنات واحدة مشتركة بين التطبيقات، ويُعتمد وصول وسيط الصفقات بشكل منفصل.')),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatButton(label: tr('Sign in with Google', 'تسجيل الدخول باستخدام Google'), loading: busy,
            onPressed: busy ? null : () => bloc.add(const AccountEntryGoogleRequested())),
        if (s.status == AccountEntryStatus.cancelled)
          ShehnatCallout(message: tr('Sign-in was cancelled.', 'تم إلغاء تسجيل الدخول.')),
      ] else ...[
        Text(tr('Create your SHEHNAT account. If you already use SHEHNAT Investor with this Google account, sign in there instead of creating another account.',
            'أنشئ حساب شهنات. إذا كنت تستخدم تطبيق المستثمر بحساب Google هذا فلا تنشئ حساباً آخر.')),
        ShehnatTextField(label: tr('First name', 'الاسم الأول'), controller: first, enabled: !busy),
        ShehnatTextField(label: tr('Display name', 'اسم العرض'), controller: display, enabled: !busy),
        if (nameMessage(s.nameError) case final String message) ShehnatCallout(message: message),
        const SizedBox(height: ShehnatSpace.space2),
        ShehnatButton(label: tr('Create account', 'إنشاء الحساب'), loading: busy,
            onPressed: busy ? null : () => bloc.add(AccountEntryCreateRequested(first.text, display.text))),
      ],
      if (s.status == AccountEntryStatus.failed)
        ShehnatCallout(message: tr('Action could not be confirmed. Refresh before retrying.', 'تعذر تأكيد الإجراء. حدّث الحالة قبل إعادة المحاولة.')),
    ]);
  });
}
