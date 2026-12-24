part of '../components.dart';

/// Section heading announced as a heading by screen readers.
class ShehnatHeading extends StatelessWidget {
  const ShehnatHeading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}
