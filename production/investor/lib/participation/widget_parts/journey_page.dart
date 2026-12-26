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
    this.appBarCenterLogo,
  });

  /// A two-line heading shown in the app bar in place of [title].
  final Widget? header;

  /// Optional centered logo that can overflow the bottom edge of the app bar.
  final Widget? appBarCenterLogo;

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
  Widget build(BuildContext c) {
    final appBar = AppBar(
      toolbarHeight: header == null
          ? null
          : MediaQuery.textScalerOf(c).scale(52) + 16,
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
      // Lines the heading up with the page content on wide screens.
      titleSpacing: header != null && MediaQuery.sizeOf(c).width >= 840
          ? ShehnatSpace.space4
          : null,
      title: header ?? Semantics(header: true, child: Text(title)),
      actionsPadding: const EdgeInsetsDirectional.only(end: ShehnatSpace.space2),
      actions: [
        if (refresh != null && !pullToRefresh)
          IconButton(
            tooltip: InvestorStrings.of(c).refresh,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ...actions,
      ],
    );
    final overflowHeight = appBarCenterLogo == null ? 0.0 : 28.0;
    return Scaffold(
      key: Key('screen-$id'),
      appBar: appBarCenterLogo == null
          ? appBar
          : PreferredSize(
              preferredSize: appBar.preferredSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  appBar,
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -overflowHeight,
                    child: IgnorePointer(
                      child: Center(child: appBarCenterLogo!),
                    ),
                  ),
                ],
              ),
            ),
      body: _refreshable(InvestorContent(
        storageKey: ValueKey('$id:$title'),
        layout: switch (id) {
          'DASH-01' ||
          'SHP-01' ||
          'INV-01' ||
          'WAL-01' => InvestorPageLayout.dashboard,
          'SHP-03' ||
          'INV-03' ||
          'PROF-01' ||
          'PROF-03' ||
          'PROF-04' ||
          'PROF-05' ||
          'PROF-DOCS' ||
          'PROF-NOTIF' ||
          'REG-12' ||
          'WAL-04' ||
          'COM-01' ||
          'EQ-01' ||
          'EQ-02' ||
          'EQ-03' ||
          'EQ-04' ||
          'EQ-07' => InvestorPageLayout.detail,
          'SHP-11' || 'REG-04' || 'WAL-02' || 'WAL-05' => InvestorPageLayout.detailedForm,
          _ => InvestorPageLayout.legacy,
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (appBarCenterLogo != null) SizedBox(height: overflowHeight),
            if (illustration != null) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ShehnatIllustration(illustration!, size: 88),
              ),
              const SizedBox(height: ShehnatSpace.space1),
            ],
            child,
          ],
        ),
      )),
    );
  }

  Widget _refreshable(Widget content) => pullToRefresh && refresh != null
      ? RefreshIndicator(onRefresh: () async => refresh!(), child: content)
      : content;
}
