part of '../components.dart';

class ShehnatButton extends StatelessWidget {
  const ShehnatButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ShehnatButtonVariant.primary,
    this.loading = false,
    this.illustration,
  });
  final String label;
  final ShehnatArt? illustration;
  final VoidCallback? onPressed;
  final ShehnatButtonVariant variant;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final active = onPressed != null && !loading;
    final (bg, fg) = switch (variant) {
      ShehnatButtonVariant.primary => (t.primary, t.onPrimary),
      ShehnatButtonVariant.danger => (t.statusNegative, t.onStatusNegative),
      ShehnatButtonVariant.signature => (
        t.signatureAccent,
        t.onSignatureAccent,
      ),
      _ => (t.surface, t.primary),
    };
    return Semantics(
      button: true,
      enabled: active,
      liveRegion: loading,
      child: FilledButton(
        onPressed: active ? onPressed : null,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          elevation: const WidgetStatePropertyAll(0.0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ShehnatRadius.control),
            ),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? t.surfaceSubtle
                : variant == ShehnatButtonVariant.ghost
                ? Colors.transparent
                : variant == ShehnatButtonVariant.primary &&
                      s.contains(WidgetState.hovered)
                ? t.primaryHover
                : bg,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? t.ink : fg,
          ),
          overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.08)),
          side: WidgetStateProperty.resolveWith(
            (s) => BorderSide(
              color: s.contains(WidgetState.focused)
                  ? t.focusRing
                  : variant == ShehnatButtonVariant.secondary
                  ? t.lineStrong
                  : Colors.transparent,
              width: s.contains(WidgetState.focused) ? 2 : 1,
            ),
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            if (loading)
              SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: t.ink),
              )
            else if (illustration != null)
              ShehnatIllustration(
                illustration!,
                size: 32,
                enabled: active,
                onDark:
                    active &&
                    bg.computeLuminance() < 0.20 &&
                    variant != ShehnatButtonVariant.ghost,
              ),
            ShehnatFitText(
              loading ? '$label — loading' : label,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
