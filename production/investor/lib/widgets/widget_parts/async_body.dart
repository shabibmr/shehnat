part of '../shared.dart';

/// One body for a screen that is loading, failed, empty, or ready.
class AsyncBody extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.loading,
    this.error,
    required this.empty,
    required this.emptyMessage,
    required this.child,
  });

  final bool loading;
  final Object? error;
  final bool empty;
  final String emptyMessage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      final loading = InvestorStrings.of(context).loading;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(semanticsLabel: loading),
              const SizedBox(height: 12),
              Text(loading),
            ],
          ),
        ),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(liveRegion:true, child:ShehnatCallout(message:errorText(error!),tone:ShehnatCalloutTone.error)),
      );
    }
    if (empty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ShehnatEmptyState(title:emptyMessage),
      );
    }
    return child;
  }
}
