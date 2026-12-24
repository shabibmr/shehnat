import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One plain-word explanation, closed until asked for. The text ships with the
/// app, so it reads the same with no connection.
class TermHelp extends StatelessWidget {
  const TermHelp({super.key, required this.title, required this.body});

  final String title, body;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ExpansionTile(
      // Without its own key it reads the page's saved scroll offset.
      key: PageStorageKey('help-$title'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: ShehnatSpace.space2),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      leading: const Icon(Icons.help_outline),
      title: Text(title),
      children: [Text(body)],
    ),
  );
}
