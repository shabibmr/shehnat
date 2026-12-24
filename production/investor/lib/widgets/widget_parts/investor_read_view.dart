part of '../investor_feedback.dart';

/// Typed read feedback; access loss stays governed by the existing ReadBloc.
class InvestorReadView<T> extends StatelessWidget {
  const InvestorReadView({
    super.key,
    required this.bloc,
    required this.builder,
    this.hasMore,
    this.quietForKyc = false,
  });

  /// Another part of the screen already asks for KYC.
  final bool quietForKyc;
  final ReadBloc<T> bloc;
  final Widget Function(T) builder;
  final bool Function(T)? hasMore;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return BlocBuilder<ReadBloc<T>, ReadState<T>>(
      bloc: bloc,
      builder: (context, state) => switch (state) {
        ReadLoading<T>() => const InvestorLoading(),
        ReadReady<T>(:final value, :final loadingMore, :final pageError) =>
          hasMore == null
              ? builder(value)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    builder(value),
                    if (pageError != null)
                      InvestorNotice(
                        message:
                            copy.olderRecordsFailed +
                            safeSupportReference(pageError),
                        tone: ShehnatCalloutTone.attention,
                      ),
                    if (loadingMore)
                      const InvestorLoading(more: true, showLabel: false),
                    if (hasMore!(value))
                      ShehnatButton(
                        label: pageError != null
                            ? copy.retryMore
                            : copy.loadMore,
                        onPressed: loadingMore
                            ? null
                            : () => bloc.add(const ReadMoreRequested()),
                        variant: ShehnatButtonVariant.secondary,
                      ),
                  ],
                ),
        ReadFailed<T>(:final error) =>
          refusedForKyc(context, error)
              ? (quietForKyc ? const SizedBox.shrink() : const KycRequired())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InvestorNotice(
                      lead: copy.unableToLoad,
                      message: participationError(error),
                      tone: ShehnatCalloutTone.error,
                    ),
                    const SizedBox(height: ShehnatSpace.space2),
                    ShehnatButton(
                      label: copy.retry,
                      onPressed: () => bloc.add(const ReadRequested()),
                    ),
                    if (error is ApiException && error.status == 403)
                      TextButton(
                        onPressed: () => context.push('/kyc/status'),
                        child: Text(copy.verification),
                      ),
                  ],
                ),
      },
    );
  }
}
