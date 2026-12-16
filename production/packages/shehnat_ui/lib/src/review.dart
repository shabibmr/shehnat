import 'package:material_ui/material_ui.dart';

/// Section heading announced as a heading by screen readers.
class ShehnatHeading extends StatelessWidget {
  const ShehnatHeading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// One review-and-confirm dialog for every financial command.
///
/// The safe action (cancel) takes initial keyboard focus so Enter never
/// confirms by accident, the title is announced as a heading and the dialog
/// scrolls under large text. Returns true only on explicit confirmation.
Future<bool> showShehnatConfirmation(
  BuildContext context, {
  required String title,
  required String summary,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Semantics(header: true, child: Text(title)),
      content: Text(summary),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialog).colorScheme.error,
                  foregroundColor: Theme.of(dialog).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}
