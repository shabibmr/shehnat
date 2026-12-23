import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Presentation-only surface shared by compact and full opportunity cards.
/// The feature supplies artwork, complete disclosures and authorized actions.
class OpportunityCardSurface extends StatelessWidget {
  const OpportunityCardSurface({
    super.key,
    required this.artwork,
    required this.details,
    this.onTap,
    this.tapKey,
  });

  final Widget artwork, details;
  final VoidCallback? onTap;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(color: t.surfaceSubtle, child: Center(child: artwork)),
        details,
      ],
    );
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.panel),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? card
          : InkWell(key: tapKey, onTap: onTap, child: card),
    );
  }
}
