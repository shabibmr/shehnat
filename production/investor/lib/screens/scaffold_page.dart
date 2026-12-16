import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

class ScaffoldPage extends StatelessWidget {
  const ScaffoldPage({
    super.key,
    required this.screenId,
    required this.title,
    required this.purpose,
    this.children = const [],
    this.illustration,
  });

  final String screenId;
  final String title;
  final String purpose;
  final List<Widget> children;
  final ShehnatArt? illustration;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: Key('screen-$screenId'),
      appBar: AppBar(title: Semantics(header: true, child: Text(title))),
      body: InvestorContent(
        storageKey: PageStorageKey('screen-$screenId'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatPanel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (illustration != null) ...[
                    ShehnatIllustration(illustration!, size: 64),
                    const SizedBox(width: ShehnatSpace.space2),
                  ],
                  Expanded(child: Text(purpose, style: text.bodyLarge)),
                ],
              ),
            ),
            const SizedBox(height: ShehnatSpace.space3),
            ...children,
          ],
        ),
      ),
    );
  }
}

class ScreenButton extends StatelessWidget {
  const ScreenButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ShehnatButtonVariant.primary,
    this.illustration,
  });

  final String label;
  final VoidCallback? onPressed;
  final ShehnatButtonVariant variant;
  final ShehnatArt? illustration;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ShehnatSpace.space1),
      child: SizedBox(
        width: double.infinity,
        child: ShehnatButton(
          label: label,
          onPressed: onPressed,
          variant: variant,
          illustration: illustration,
        ),
      ),
    );
  }
}
