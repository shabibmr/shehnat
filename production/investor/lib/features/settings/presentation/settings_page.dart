import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/notifications/presentation/notification_settings_card.dart';
import 'package:shehnat_investor/features/notifications/service/notification_coordinator.dart';
import 'package:shehnat_investor/features/settings/presentation/investor_preferences_cubit.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/segmented_tabs.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Appearance and balance-display preferences for the investor app.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final cubit = context.watch<InvestorPreferencesCubit?>();
    return JourneyPage(
      id: 'PROF-05',
      title: copy.screenTitle('PROF-05'),
      child: cubit == null
          ? _body(context, copy, const InvestorPreferences(), null)
          : BlocBuilder<InvestorPreferencesCubit, InvestorPreferences>(
              bloc: cubit,
              builder: (context, prefs) => _body(context, copy, prefs, cubit),
            ),
    );
  }

  Widget _body(
    BuildContext context,
    InvestorStrings copy,
    InvestorPreferences prefs,
    InvestorPreferencesCubit? cubit,
  ) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        if (context.read<NotificationCoordinator?>() case final notifications?
            when notifications.supported)
          NotificationSettingsCard(notifications: notifications),
        Material(
          color: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShehnatRadius.card),
            side: BorderSide(color: t.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ShehnatSpace.space1,
              children: [
                ShehnatSectionHeader(title: copy.settingsAppearance),
                Text(
                  copy.settingsThemeMode,
                  style: text.labelLarge?.copyWith(color: t.inkMuted),
                ),
                ShehnatSegmentedTabs(
                  tabs: [
                    (
                      key: const Key('settings-theme-light'),
                      label: copy.settingsThemeLight,
                    ),
                    (
                      key: const Key('settings-theme-dark'),
                      label: copy.settingsThemeDark,
                    ),
                  ],
                  selectedIndex: prefs.themeMode == ThemeMode.dark ? 1 : 0,
                  onSelected: (index) {
                    cubit?.setThemeMode(
                      index == 1 ? ThemeMode.dark : ThemeMode.light,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        Material(
          color: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShehnatRadius.card),
            side: BorderSide(color: t.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ShehnatSpace.space1,
              children: [
                ShehnatSectionHeader(title: copy.settingsPrivacy),
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    key: const Key('settings-hide-balance-default'),
                    contentPadding: EdgeInsets.zero,
                    value: prefs.hideBalanceByDefault,
                    title: Text(copy.settingsHideBalanceByDefault),
                    subtitle: Text(copy.settingsHideBalanceDescription),
                    onChanged: cubit?.setHideBalanceByDefault,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
