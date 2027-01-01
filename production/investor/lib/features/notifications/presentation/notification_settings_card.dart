import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import '../data/notification_message.dart';
import '../service/notification_coordinator.dart';

class NotificationSettingsCard extends StatelessWidget {
  const NotificationSettingsCard({super.key, required this.notifications});

  final NotificationCoordinator notifications;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListenableBuilder(
          listenable: notifications,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatSectionHeader(title: copy.notificationSettingsTitle),
              for (final group in NoticeGroup.values)
                SwitchListTile(
                  key: Key('settings-notify-${group.name}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(switch (group) {
                    NoticeGroup.identity => copy.notificationGroupIdentity,
                    NoticeGroup.investments =>
                      copy.notificationGroupInvestments,
                    NoticeGroup.shipments => copy.notificationGroupShipments,
                    NoticeGroup.money => copy.notificationGroupMoney,
                  }),
                  value: notifications.enabled(group),
                  onChanged: (value) => notifications.setEnabled(group, value),
                ),
              // A browser has no settings page an app can open.
              if (!kIsWeb)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => AppSettings.openAppSettings(
                      type: AppSettingsType.notification,
                    ),
                    child: Text(copy.notificationSystemSettings),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
