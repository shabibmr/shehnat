part of '../scaffold_page.dart';

class ScreenButton extends StatelessWidget {
  const ScreenButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ShehnatButtonVariant.primary,
    this.illustration,
  });

  final String label;
  final VoidCallback? onPressed;
  final ShehnatButtonVariant variant;
  final ShehnatArt? illustration;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ShehnatSpace.space1),
      child: SizedBox(
        width: double.infinity,
        child: ShehnatButton(
          label: label,
          onPressed: onPressed,
          variant: variant,
          illustration: illustration,
        ),
      ),
    );
  }
}
