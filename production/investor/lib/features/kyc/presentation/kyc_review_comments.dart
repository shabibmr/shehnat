import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

import '../data/kyc_comment_repository.dart';

/// Explicitly opened, read-only participant history; no internal staff data.
class KycReviewComments extends StatefulWidget {
  const KycReviewComments({
    super.key,
    required this.api,
    required this.applicationId,
    required this.isCurrent,
  });
  final InvestorApi api;
  final String applicationId;
  final bool Function() isCurrent;
  @override
  State<KycReviewComments> createState() => _KycReviewCommentsState();
}

class _KycReviewCommentsState extends State<KycReviewComments> {
  bool _opened = false;
  @override
  Widget build(BuildContext context) {
    if (!widget.isCurrent()) return const SizedBox.shrink();
    final copy = InvestorStrings.of(context);
    if (!_opened) {
      return TextButton(
        onPressed: () => setState(() => _opened = true),
        child: Text(InvestorStrings.of(context).viewReviewComments),
      );
    }
    final repository = KycCommentRepository(
      widget.api,
      widget.applicationId,
      isCurrent: widget.isCurrent,
    );
    return BlocProvider<ReadBloc<KycCommentPage>>(
      create: (_) =>
          ReadBloc<KycCommentPage>(repository.load, loadMore: repository.more)
            ..add(const ReadRequested()),
      child: BlocBuilder<ReadBloc<KycCommentPage>, ReadState<KycCommentPage>>(
        builder: (context, state) {
          if (!widget.isCurrent()) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatSectionHeader(title: copy.reviewCommentsTitle),
              switch (state) {
                ReadLoading<KycCommentPage>() => const InvestorLoading(),
                ReadFailed<KycCommentPage>() => InvestorNotice(
                  message: copy.reviewCommentsFailed,
                ),
                ReadReady<KycCommentPage>(
                  :final value,
                  :final loadingMore,
                  :final pageError,
                ) =>
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (value.items.isEmpty) Text(copy.reviewCommentsEmpty),
                      for (final comment in value.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: ShehnatPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  comment.authoredByMe
                                      ? copy.commentAuthorYou
                                      : copy.commentAuthorTeam,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  formatInstant(context, comment.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                SelectableText(comment.body),
                              ],
                            ),
                          ),
                        ),
                      if (pageError != null)
                        InvestorNotice(message: copy.reviewCommentsMoreFailed),
                      if (loadingMore)
                        const InvestorLoading(more: true, showLabel: false),
                      if (value.nextBefore != null)
                        TextButton(
                          onPressed: loadingMore
                              ? null
                              : () => context
                                    .read<ReadBloc<KycCommentPage>>()
                                    .add(const ReadMoreRequested()),
                          child: Text(copy.reviewCommentsLoadMore),
                        ),
                    ],
                  ),
              },
              TextButton(
                onPressed: () => context.read<ReadBloc<KycCommentPage>>().add(
                  const ReadRequested(),
                ),
                child: Text(copy.reviewCommentsRefresh),
              ),
              TextButton(
                onPressed: () => setState(() => _opened = false),
                child: Text(copy.reviewCommentsHide),
              ),
            ],
          );
        },
      ),
    );
  }
}
