part of '../components.dart';

class ShehnatPanel extends StatelessWidget {
  const ShehnatPanel({
    super.key,
    this.title,
    this.eyebrow,
    required this.child,
    this.deep = false,
    this.illustration,
  });
  final ShehnatArt? illustration;
  final String? title, eyebrow;
  final Widget child;
  final bool deep;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final theme = Theme.of(c);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: deep ? t.signatureBg : t.surface,
        border: Border.all(color: deep ? t.signatureBg : t.line),
        borderRadius: BorderRadius.circular(ShehnatRadius.panel),
      ),
      child: Theme(
        data: theme.copyWith(
          textTheme: deep
              ? theme.textTheme.apply(
                  bodyColor: t.signatureInk,
                  displayColor: t.signatureInk,
                )
              : theme.textTheme,
        ),
        child: DefaultTextStyle(
          style: theme.textTheme.bodyLarge!.copyWith(
            color: deep ? t.signatureInk : t.ink,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: deep ? t.signatureAccent : t.accentText,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (title != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (illustration != null) ...[
                      ShehnatIllustration(
                        illustration!,
                        size: 44,
                        onDark: deep && t.signatureBg.computeLuminance() < 0.20,
                      ),
                      const SizedBox(width: ShehnatSpace.space1),
                    ],
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title!,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: deep ? t.signatureInk : t.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}
