import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import '../service/notification_coordinator.dart';

/// Says why before the system permission dialog appears.
class NotificationPrompt extends StatelessWidget {
  const NotificationPrompt({
    super.key,
    required this.notifications,
    required this.child,
  });

  final NotificationCoordinator notifications;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: notifications,
    child: child,
    builder: (context, child) {
      final copy = InvestorStrings.of(context);
      return Stack(
        children: [
          child!,
          if (notifications.promptNeeded)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Card(
                  key: const Key('notification-prompt'),
                  margin: const EdgeInsets.all(ShehnatSpace.space2),
                  child: Padding(
                    padding: const EdgeInsets.all(ShehnatSpace.space2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: ShehnatSpace.space1,
                      children: [
                        Text(copy.notificationPromptText),
                        OverflowBar(
                          spacing: ShehnatSpace.space1,
                          children: [
                            TextButton(
                              onPressed: notifications.dismissPrompt,
                              child: Text(copy.notificationPromptLater),
                            ),
                            FilledButton(
                              onPressed: notifications.allow,
                              child: Text(copy.notificationPromptAllow),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
