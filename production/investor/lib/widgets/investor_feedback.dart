import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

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

class InvestorNotice extends StatelessWidget {
  const InvestorNotice({
    super.key,
    this.lead,
    required this.message,
    this.tone = ShehnatCalloutTone.info,
  });
  final String? lead;
  final String message;
  final ShehnatCalloutTone tone;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: ShehnatCallout(lead: lead, message: message, tone: tone),
  );
}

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
