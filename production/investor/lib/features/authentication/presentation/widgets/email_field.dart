import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

/// Email input shared by sign-in, registration and password reset.
class EmailField extends StatelessWidget {
  const EmailField({
    super.key,
    required this.controller,
    required this.enabled,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.emailAddress,
      textInputAction: textInputAction,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const [AutofillHints.email],
      decoration: InputDecoration(labelText: copy.emailAddress),
      onFieldSubmitted: (_) => onSubmitted?.call(),
      // The provider decides what is valid; this only catches slips.
      validator: (value) =>
          RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(value?.trim() ?? '')
          ? null
          : copy.enterYourEmail,
    );
  }
}
