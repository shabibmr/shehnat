part of '../investor_feedback.dart';

class InvestorLoading extends StatelessWidget {
  const InvestorLoading({super.key, this.more = false, this.showLabel = true});
  final bool more, showLabel;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final label = more ? copy.loadingMore : copy.loading;
    return Semantics(
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(),
          if (showLabel) ...[
            const SizedBox(height: ShehnatSpace.space2),
            Text(more ? label : '$label…', textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
