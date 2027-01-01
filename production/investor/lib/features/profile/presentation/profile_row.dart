import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One tappable line of the Account page, closed by a thin divider.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.chevron = true,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool chevron;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          minVerticalPadding: ShehnatSpace.space2,
          leading: icon == null ? null : Icon(icon),
          title: Text(label),
          trailing: chevron ? const Icon(Icons.chevron_right) : null,
          onTap: onTap,
        ),
        const Divider(height: 1),
      ],
    ),
  );
}
