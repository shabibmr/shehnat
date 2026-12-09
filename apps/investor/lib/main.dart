import 'package:flutter/material.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main() => runApp(const ShehnatApp());

/// Shehnat Investor. Screens go under lib/features/<area>/.
class ShehnatApp extends StatelessWidget {
  const ShehnatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shehnat Investor',
      theme: shehnatTheme(),
      home: const Scaffold(body: Center(child: Text('Shehnat Investor'))),
    );
  }
}
