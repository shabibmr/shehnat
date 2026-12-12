import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

class ScaffoldPage extends StatelessWidget {
  const ScaffoldPage({
    super.key,
    required this.screenId,
    required this.title,
    required this.purpose,
    this.children = const [],
  });

  final String screenId;
  final String title;
  final String purpose;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: Key('screen-$screenId'),
      appBar: AppBar(title: Text(title)),
      body: InvestorContent(
        storageKey: PageStorageKey('screen-$screenId'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(purpose, style: text.bodyLarge),
            const SizedBox(height: ShehnatSpace.space2),
            ...children,
          ],
        ),
      ),
    );
  }
}

class ScreenButton extends StatelessWidget {
  const ScreenButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(width: double.infinity,child: ShehnatButton(label:label,onPressed:onPressed)),
    );
  }
}
