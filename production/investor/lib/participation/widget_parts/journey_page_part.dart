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
    this.appBarLogo,
    this.pinned,
  });

  /// Stays under the app bar while [child] scrolls.
  final Widget? pinned;

  /// A two-line heading shown in the app bar in place of [title].
  final Widget? header;

  /// Optional logo at the leading end that overflows the bottom of the app bar.
  /// The [header] is then pushed to the trailing side. The content starts right
  /// under the bar, so its first row must keep clear of the logo.
  final Widget? appBarLogo;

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
      titleSpacing: (header != null || appBarLogo != null) &&
              MediaQuery.sizeOf(c).width >= 840
          ? ShehnatSpace.space4
          : null,
      centerTitle: (header == null && appBarLogo == null) ? null : false,
      title: header == null
          ? appBarLogo ?? Semantics(header: true, child: Text(title))
          : appBarLogo == null
          ? header
          : Padding(
              // Keeps the heading clear of the logo.
              padding: const EdgeInsetsDirectional.only(start: 88),
              child: SizedBox(width: double.infinity, child: header),
            ),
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
    final inlineLogo = appBarLogo != null && header == null;
    final overflowHeight = appBarLogo == null || inlineLogo ? 0.0 : 28.0;
    return Scaffold(
      key: Key('screen-$id'),
      appBar: appBarLogo == null || inlineLogo
          ? appBar
          : PreferredSize(
              preferredSize: appBar.preferredSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  appBar,
                  PositionedDirectional(
                    start: ShehnatSpace.space1,
                    bottom: -overflowHeight,
                    child: IgnorePointer(child: appBarLogo!),
                  ),
                ],
              ),
            ),
      body: _withPinned(_refreshable(InvestorContent(
        storageKey: ValueKey('$id:$title'),
        topPadding: appBarLogo != null && header == null ? 0 : null,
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
      ))),
    );
  }

  Widget _withPinned(Widget content) => pinned == null
      ? content
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pinned!,
            Expanded(child: content),
          ],
        );

  Widget _refreshable(Widget content) => pullToRefresh && refresh != null
      ? RefreshIndicator(onRefresh: () async => refresh!(), child: content)
      : content;
}
