part of '../components.dart';

/// A visual shortcut; a null callback stays disabled. Eligibility and commands
/// remain entirely with the host application.
class ShehnatQuickAction extends StatelessWidget {
  const ShehnatQuickAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.illustration,
  });

  final String label;
  final IconData icon;
  final ShehnatArt? illustration;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.all(ShehnatSpace.space2),
        foregroundColor: t.primary,
        side: BorderSide(color: t.lineStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.control),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (illustration == null)
            Icon(icon, size: 24)
          else
            ShehnatIllustration(
              illustration!,
              size: 48,
              enabled: onPressed != null,
            ),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatFitText(label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
