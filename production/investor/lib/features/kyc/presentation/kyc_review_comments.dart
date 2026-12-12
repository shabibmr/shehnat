import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import '../data/kyc_comment_repository.dart';

/// Explicitly opened, read-only participant history; no internal staff data.
class KycReviewComments extends StatefulWidget {
  const KycReviewComments({super.key,required this.api,required this.applicationId,required this.isCurrent});
  final InvestorApi api;
  final String applicationId;
  final bool Function() isCurrent;
  @override
  State<KycReviewComments> createState()=>_KycReviewCommentsState();
}

class _KycReviewCommentsState extends State<KycReviewComments> {
  bool _opened=false;
  @override
  Widget build(BuildContext context) {
    if(!widget.isCurrent())return const SizedBox.shrink();
    if(!_opened) {
      return TextButton(onPressed:()=>setState(()=>_opened=true),child:const Text('View review comments'));
    }
    final repository=KycCommentRepository(widget.api,widget.applicationId,isCurrent:widget.isCurrent);
    return BlocProvider<ReadBloc<KycCommentPage>>(
      create:(_)=>ReadBloc<KycCommentPage>(repository.load,loadMore:repository.more)..add(const ReadRequested()),
      child:BlocBuilder<ReadBloc<KycCommentPage>,ReadState<KycCommentPage>>(
        builder:(context,state) {
          if(!widget.isCurrent())return const SizedBox.shrink();
          return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text('Review comments',style:Theme.of(context).textTheme.titleLarge),
            const Text('Comments shared with you for this application.'),
            switch(state) {
              ReadLoading<KycCommentPage>()=>const LinearProgressIndicator(),
              ReadFailed<KycCommentPage>()=>const Text('Unable to load review comments.'),
              ReadReady<KycCommentPage>(:final value,:final loadingMore,:final pageError)=>Column(
                crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  if(value.items.isEmpty)const Text('No shared review comments.'),
                  for(final comment in value.items)
                    Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(
                      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                        Text(comment.authoredByMe?'You':'Review team',style:Theme.of(context).textTheme.titleSmall),
                        Text(comment.createdAt.toUtc().toIso8601String()),
                        SelectableText(comment.body),
                      ])),
                  if(pageError!=null)const Text('Unable to load more comments. Retry or refresh.'),
                  if(loadingMore)const LinearProgressIndicator(),
                  if(value.nextBefore!=null)TextButton(onPressed:loadingMore?null:()=>context.read<ReadBloc<KycCommentPage>>().add(const ReadMoreRequested()),child:const Text('Load more review comments')),
                ]),
            },
            TextButton(onPressed:()=>context.read<ReadBloc<KycCommentPage>>().add(const ReadRequested()),child:const Text('Refresh review comments')),
            TextButton(onPressed:()=>setState(()=>_opened=false),child:const Text('Hide review comments')),
          ]);
        },
      ),
    );
  }
}
