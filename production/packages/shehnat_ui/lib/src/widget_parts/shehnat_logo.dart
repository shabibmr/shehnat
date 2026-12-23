part of '../components.dart';

/// Uses the unchanged full lockup. No symbol-only asset was provided.
class ShehnatLogo extends StatelessWidget {
  const ShehnatLogo({super.key, this.width = 160}) : assert(width >= 160);
  final double width;
  @override
  Widget build(BuildContext c) => Container(
    color: Colors.white,
    padding: const EdgeInsets.all(16),
    child: Image.asset(
      'assets/images/logo.png',
      package: 'shehnat_ui',
      width: width,
      height: width,
      fit: BoxFit.contain,
      semanticLabel: 'Shehnat Halal Investments',
    ),
  );
}
