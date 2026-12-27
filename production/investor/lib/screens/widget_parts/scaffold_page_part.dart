part of '../scaffold_page.dart';

class ScaffoldPage extends StatelessWidget {
  const ScaffoldPage({
    super.key,
    required this.screenId,
    required this.title,
    required this.purpose,
    this.children = const [],
    this.illustration,
    this.layout = InvestorPageLayout.legacy,
  });

  final String screenId;
  final String title;
  final String purpose;
  final InvestorPageLayout layout;
  final List<Widget> children;
  final ShehnatArt? illustration;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: Key('screen-$screenId'),
      appBar: AppBar(title: Semantics(header: true, child: Text(title))),
      body: InvestorContent(
        layout: layout,
        storageKey: PageStorageKey('screen-$screenId'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(key: const Key('investor-page-introduction'), builder: (context, constraints) {
              final message = Text(purpose, style: text.bodyMedium);
              if (illustration == null) return message;
              final art = ShehnatIllustration(illustration!, size: 88);
              if (constraints.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22) {
                return Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [art, message]);
              }
              return Row(children: [
                Expanded(child: message),
                const SizedBox(width: ShehnatSpace.space1),
                art,
              ]);
            }),
            const SizedBox(height: ShehnatSpace.space2),
            ...children,
          ],
        ),
      ),
    );
  }
}
