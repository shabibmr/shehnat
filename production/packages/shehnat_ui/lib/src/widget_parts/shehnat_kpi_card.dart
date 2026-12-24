part of '../components.dart';

class ShehnatKpiCard extends StatelessWidget {
  const ShehnatKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.currency,
    this.asOf,
    this.source,
    this.signature = false,
    this.illustration,
  });
  final String label, value, currency;
  final String? asOf, source;
  final bool signature;
  final ShehnatArt? illustration;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: signature ? t.signatureBg : t.surface,
          border: Border.all(color: signature ? t.signatureBg : t.line),
          borderRadius: BorderRadius.circular(
            signature ? ShehnatRadius.panel : ShehnatRadius.card,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(c).textTheme.bodySmall?.copyWith(
                      color: signature ? t.signatureAccent : t.ink,
                    ),
                  ),
                ),
                if (illustration != null && MediaQuery.sizeOf(c).width >= 360)
                  ShehnatIllustration(
                    illustration!,
                    size: 56,
                    onDark:
                        signature && t.signatureBg.computeLuminance() < 0.20,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: ShehnatSpace.space1,
              textDirection: TextDirection.ltr,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ShehnatFitText(
                  _displayMoney(currency, value),
                  textDirection: TextDirection.ltr,
                  style: Theme.of(c).textTheme.displaySmall?.copyWith(
                    fontFamily: 'Inter',
                    package: 'shehnat_ui',
                    fontSize: 36,
                    height: 44 / 36,
                    color: signature ? t.signatureInk : t.ink,
                    fontFeatures: _numbers,
                  ),
                ),
              ],
            ),
            if (asOf != null) const SizedBox(height: 8),
            if (asOf != null)
              Text(
                'As of $asOf',
                style: Theme.of(c).textTheme.bodySmall?.copyWith(
                  color: signature ? t.signatureMuted : t.inkMuted,
                ),
              ),
            if (source != null)
              Text(
                'Source: $source',
                style: Theme.of(c).textTheme.bodySmall?.copyWith(
                  color: signature ? t.signatureMuted : t.inkMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
