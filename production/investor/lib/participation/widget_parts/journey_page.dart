part of '../journey_page.dart';

class JourneyPage extends StatelessWidget {
  const JourneyPage({
    super.key,
    required this.id,
    required this.title,
    required this.child,
    this.refresh,
    this.pullToRefresh = false,
    this.illustration,
    this.actions = const [],
    this.emerald = false,
    this.header,
    this.backgroundColor,
  });

  /// A two-line heading shown in the app bar in place of [title].
  final Widget? header;
  final Color? backgroundColor;

  /// Deep-emerald app bar for the two showcase screens.
  final bool emerald;
  final List<Widget> actions;
  final String id, title;
  final ShehnatArt? illustration;
  final Widget child;
  final VoidCallback? refresh;

  /// Pulling the page down calls [refresh], in place of the button.
  final bool pullToRefresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    backgroundColor: backgroundColor,
    appBar: AppBar(
      toolbarHeight: header == null
          ? null
          : MediaQuery.textScalerOf(c).scale(52) + 16,
      backgroundColor: emerald ? ShehnatTokens.of(c).signatureBg : backgroundColor,
      surfaceTintColor: backgroundColor == null ? null : Colors.transparent,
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
      // Lines the heading up with the page content on wide screens.
      titleSpacing: header != null && MediaQuery.sizeOf(c).width >= 840
          ? ShehnatSpace.space4
          : null,
      title: header ?? Semantics(header: true, child: Text(title)),
      actions: [
        if (refresh != null && !pullToRefresh)
          IconButton(
            tooltip: InvestorStrings.of(c).refresh,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ...actions,
      ],
    ),
    body: _refreshable(InvestorContent(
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
    )),
  );

  Widget _refreshable(Widget content) => pullToRefresh && refresh != null
      ? RefreshIndicator(onRefresh: () async => refresh!(), child: content)
      : content;
}
