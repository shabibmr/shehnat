// Debug-only independent fixture using synthetic data.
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
  static const _samples = <String, int?>{
    '0%': 0,
    '41.05%': 4105,
    '75%': 7500,
    '100%': 10000,
    'Missing': null,
    'Below range': -1,
    'Above range': 10001,
  };

  int? _points = 4105;
  int _presses = 0;
  bool _loading = false;
  bool _reducedMotion = false;
  bool _animate = true;
  bool _tickers = true;
  bool _showLabel = true;
  bool _rtl = false;
  bool _mint = false;
  bool _compact = false;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final direction = _rtl ? TextDirection.rtl : TextDirection.ltr;
    final size = _compact ? 24.0 : 44.0;
    final theme = shehnatTheme(mint: _mint);
    return Theme(
      data: theme,
      child: MediaQuery(
        data: media.copyWith(
          disableAnimations: media.disableAnimations || _reducedMotion,
        ),
        child: Directionality(
          textDirection: direction,
          child: Scaffold(
            appBar: AppBar(title: const Text('Ship Animation Gallery')),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                        child: TickerMode(
                          enabled: _tickers,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: SizedBox(
                              width: _compact ? 144 : double.infinity,
                              child: ShehnatShipProgressIndicator(
                                basisPoints: _points,
                                label: _rtl
                                    ? 'تقدم التمويل'
                                    : 'Funding progress',
                                unavailableLabel: _rtl
                                    ? 'غير متاح'
                                    : 'Unavailable',
                                animate: _animate,
                                showLabel: _showLabel,
                                shipSize: size,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Slider(
                      label: '${_points ?? 0} bp',
                      value: (_points ?? 0).clamp(0, 10000).toDouble(),
                      max: 10000,
                      onChanged: (value) =>
                          setState(() => _points = value.round()),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final sample in _samples.entries)
                          ChoiceChip(
                            label: Text(sample.key),
                            selected: _points == sample.value,
                            onSelected: (_) =>
                                setState(() => _points = sample.value),
                          ),
                      ],
                    ),
                    const Divider(),
                    TickerMode(
                      enabled: _tickers,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SizedBox(
                          width: _compact ? 144 : double.infinity,
                          child: ShehnatShipProgressIndicator.indeterminate(
                            label: _rtl
                                ? 'جارٍ التحميل'
                                : 'Waiting for progress',
                            animate: _animate,
                            showLabel: _showLabel,
                            shipSize: size,
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    const Text('Loading transition'),
                    FilledButton.tonal(
                      onPressed: () => setState(() => _loading = !_loading),
                      child: Text(
                        _loading ? 'Finish loading' : 'Start loading',
                      ),
                    ),
                    ShehnatShipLoading(
                      loading: _loading,
                      label: _rtl ? 'جارٍ التحميل' : 'Loading',
                      animate: _animate,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const TextField(
                            decoration: InputDecoration(
                              labelText: 'Text retained after loading',
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _presses++),
                            child: Text('Test action ($_presses)'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    SwitchListTile(
                      title: const Text('Animate widgets'),
                      value: _animate,
                      onChanged: (value) => setState(() => _animate = value),
                    ),
                    SwitchListTile(
                      title: const Text('Enable indicator tickers'),
                      value: _tickers,
                      onChanged: (value) => setState(() => _tickers = value),
                    ),
                    SwitchListTile(
                      title: const Text('Simulate reduced motion'),
                      value: _reducedMotion,
                      onChanged: (value) =>
                          setState(() => _reducedMotion = value),
                    ),
                    SwitchListTile(
                      title: const Text('Show indicator labels'),
                      value: _showLabel,
                      onChanged: (value) => setState(() => _showLabel = value),
                    ),
                    SwitchListTile(
                      title: const Text('Compact track and ship'),
                      value: _compact,
                      onChanged: (value) => setState(() => _compact = value),
                    ),
                    SwitchListTile(
                      title: const Text('Mint theme'),
                      value: _mint,
                      onChanged: (value) => setState(() => _mint = value),
                    ),
                    SwitchListTile(
                      title: const Text('Right to left'),
                      value: _rtl,
                      onChanged: (value) => setState(() => _rtl = value),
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
}
