part of '../investor_feedback.dart';

class InvestorLoading extends StatelessWidget {
  const InvestorLoading({super.key, this.more = false, this.showLabel = true});
  final bool more, showLabel;
  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<QuietLoading>() != null) {
      return const SizedBox.shrink();
    }
    final copy = InvestorStrings.of(context);
    final label = more ? copy.loadingMore : copy.loading;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!still) const LinearProgressIndicator(),
          if (showLabel || still) ...[
            if (!still) const SizedBox(height: ShehnatSpace.space2),
            Text(more ? label : '$label…', textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
