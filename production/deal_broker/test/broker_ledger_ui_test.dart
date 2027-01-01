import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_deal_broker/core/ui/broker_ledger.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main() {
  for (final width in [390.0, 1024.0]) {
    testWidgets('Broker ledger components render cleanly at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: shehnatTheme(),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const BrokerHeroCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Available Wallet Balance'),
                      Text('\$48,500.00'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const BrokerKpiStrip(
                  items: [
                    BrokerKpiItem(label: 'Live Listings', value: '2'),
                    BrokerKpiItem(label: 'In Review', value: '1'),
                    BrokerKpiItem(label: 'Realised Earnings', value: '+\$6,898'),
                    BrokerKpiItem(label: 'Needs Attention', value: '3'),
                  ],
                ),
                const SizedBox(height: 16),
                const BrokerSectionHeader(
                  title: 'Containers in Execution',
                  subtitle: 'Derived from verified shipment steps.',
                ),
                const SizedBox(height: 12),
                BrokerContainerDoorCard(
                  eyebrow: 'LST-1004 · SHP-104A',
                  title: '40ft Reefer — 22 MT Medjool Dates',
                  doorIndex: 3,
                  onTap: () => tapped = true,
                  body: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrokerStatusPill(status: 'live'),
                      SizedBox(height: 8),
                      BrokerKvRow(
                        label: 'Goods cost',
                        value: '\$64,000.00',
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Available Wallet Balance'), findsOneWidget);
      expect(find.text('Containers in Execution'), findsOneWidget);
      expect(find.text('live'), findsOneWidget);
      await tester.tap(find.text('40ft Reefer — 22 MT Medjool Dates'));
      expect(tapped, isTrue);
    });
  }
}
