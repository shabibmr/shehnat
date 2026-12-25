// Debug-only independent fixture. No API clients, auth, or financial commands.
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main() {
  if (!kDebugMode) {
    throw UnsupportedError('Ship progress gallery is debug-only.');
  }
  runApp(const MaterialApp(home: ShipProgressGallery()));
}

class ShipProgressGallery extends StatefulWidget {
  const ShipProgressGallery({super.key});

  @override
  State<ShipProgressGallery> createState() => _ShipProgressGalleryState();
}

class _ShipProgressGalleryState extends State<ShipProgressGallery> {
  double progress = 41;
  bool loading = false;
  bool reduced = false;
  bool rtl = false;
  bool mint = false;

  @override
  Widget build(BuildContext context) => Theme(
    data: shehnatTheme(mint: mint),
    child: MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: const Text('Ship Progress Gallery')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Text('Synthetic Data Only'),
                ShehnatShipProgressIndicator(
                  basisPoints: (progress * 100).round(),
                  label: 'Funding Progress',
                  unavailableLabel: 'Unavailable',
                ),
                Slider(
                  value: progress,
                  max: 100,
                  onChanged: (value) => setState(() => progress = value),
                ),
                const Divider(),
                const ShehnatShipProgressIndicator.indeterminate(
                  label: 'Loading',
                ),
                const Divider(),
                ShehnatShipLoading(
                  loading: loading,
                  label: 'Loading',
                  child: const Text('Content Ready'),
                ),
                SwitchListTile(
                  title: const Text('Loading'),
                  value: loading,
                  onChanged: (value) => setState(() => loading = value),
                ),
                SwitchListTile(
                  title: const Text('Reduced Motion'),
                  value: reduced,
                  onChanged: (value) => setState(() => reduced = value),
                ),
                SwitchListTile(
                  title: const Text('Mint Theme'),
                  value: mint,
                  onChanged: (value) => setState(() => mint = value),
                ),
                SwitchListTile(
                  title: const Text('RTL'),
                  value: rtl,
                  onChanged: (value) => setState(() => rtl = value),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    ),
  );
}
