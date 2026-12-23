part of '../journey_page.dart';

class JourneyPage extends StatelessWidget {
  const JourneyPage({
    super.key,
    required this.id,
    required this.title,
    required this.child,
    this.refresh,
    this.illustration,
    this.actions = const [],
    this.emerald = false,
  });

  /// Deep-emerald app bar for the two showcase screens.
  final bool emerald;
  final List<Widget> actions;
  final String id, title;
  final ShehnatArt? illustration;
  final Widget child;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    appBar: AppBar(
      backgroundColor: emerald ? ShehnatTokens.of(c).signatureBg : null,
      foregroundColor: emerald ? ShehnatTokens.of(c).signatureInk : null,
      iconTheme: emerald
          ? IconThemeData(color: ShehnatTokens.of(c).signatureAccent)
          : null,
      actionsIconTheme: emerald
          ? IconThemeData(color: ShehnatTokens.of(c).signatureAccent)
          : null,
      titleTextStyle: emerald
          ? Theme.of(c).textTheme.headlineSmall?.copyWith(
              color: ShehnatTokens.of(c).signatureInk,
              fontWeight: FontWeight.w700,
            )
          : null,
      shape: emerald
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(ShehnatRadius.panel),
              ),
            )
          : null,
      title: Semantics(header: true, child: Text(title)),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: InvestorStrings.of(c).refresh,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ...actions,
      ],
    ),
    body: InvestorContent(
      storageKey: ValueKey('$id:$title'),
      layout: switch (id) {
        'DASH-01' ||
        'SHP-01' ||
        'INV-01' ||
        'WAL-01' => InvestorPageLayout.dashboard,
        'SHP-03' || 'INV-03' => InvestorPageLayout.detail,
        'SHP-11' => InvestorPageLayout.detailedForm,
        _ => InvestorPageLayout.legacy,
      },
      child: illustration == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ShehnatIllustration(illustration!, size: 88),
                ),
                const SizedBox(height: ShehnatSpace.space1),
                child,
              ],
            ),
    ),
  );
}
