part of '../home_overview.dart';

/// Compact horizontal lockup using the original branded emblem.
class HomeBrandHeader extends StatelessWidget {
  const HomeBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final tokens = ShehnatTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final emblem = ClipRect(
      child: Align(
        alignment: const Alignment(0, -.75),
        widthFactor: .66,
        heightFactor: .62,
        child: Image.asset(
          'assets/images/logo.png',
          package: 'shehnat_ui',
          width: 72,
          height: 72,
          excludeFromSemantics: true,
        ),
      ),
    );
    return Row(
      key: const Key('home-brand-header'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dark)
          DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xFFF9F4EB),
              shape: BoxShape.circle,
            ),
            child: emblem,
          )
        else
          emblem,
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy.homeBrand,
                style: text.titleLarge?.copyWith(
                  color: tokens.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              ShehnatFitText(
                copy.homeBrandTagline,
                style: text.labelSmall?.copyWith(
                  color: dark ? tokens.inkMuted : const Color(0xFF856225),
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
