part of '../components.dart';

class ShehnatTextField extends StatelessWidget {
  const ShehnatTextField({
    super.key,
    required this.label,
    this.controller,
    this.helperText,
    this.validator,
    this.enabled = true,
    this.keyboardType,
    this.onChanged,
    this.readOnly = false,
    this.obscureText = false,
    this.suffixIcon,
  });
  final String label;
  final String? helperText;
  final TextEditingController? controller;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final bool readOnly, obscureText;

  /// Caller-controlled affordance with an accessible action label.
  final Widget? suffixIcon;
  @override
  Widget build(BuildContext c) => TextFormField(
    controller: controller,
    enabled: enabled,
    readOnly: readOnly,
    obscureText: obscureText,
    validator: validator,
    keyboardType: keyboardType,
    onChanged: onChanged,
    style: Theme.of(c).textTheme.bodyLarge,
    decoration: InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      suffixIcon: suffixIcon,
      helperText: helperText,
      helperMaxLines: 4,
      errorMaxLines: 4,
    ),
  );
}
