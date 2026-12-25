part of '../opportunity_card.dart';

/// The ship that marks how far funding has got, facing the destination.
class SailingShip extends StatelessWidget {
  const SailingShip({super.key});

  @override
  Widget build(BuildContext context) => Transform.flip(
    // The artwork itself faces left.
    flipX: Directionality.of(context) == TextDirection.ltr,
    child: const InvestorHeroArt(InvestorIllustration.ship, size: 52),
  );
}
