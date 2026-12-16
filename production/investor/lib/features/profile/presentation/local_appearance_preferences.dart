import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Device-local presentation preference, not an account or financial setting.
class LocalAppearancePreferences {
  const LocalAppearancePreferences({required this.mint, required this.onChanged});
  final bool mint;
  final ValueChanged<bool> onChanged;
}

class LocalAppearancePanel extends StatelessWidget {
  const LocalAppearancePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final preference = context.watch<LocalAppearancePreferences?>();
    if (preference == null) return const SizedBox.shrink();
    return ShehnatPanel(
      title: 'Appearance and language',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: const Key('local-mint-appearance'),
            title: const Text('Mint appearance'),
            subtitle: Text(preference.mint ? 'Mint' : 'Light'),
            value: preference.mint,
            onChanged: preference.onChanged,
          ),
          const ListTile(
            title: Text('Language'),
            subtitle: Text('English'),
          ),
          const Text('Appearance is a local display preference. English is the currently supported language.'),
        ],
      ),
    );
  }
}
