import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import '../domain/guide_catalog.dart';

/// Progress is local and contains article revision IDs only, never financial
/// state or account details. The host must scope the Cubit to the current user.
class GuideProgressCubit extends Cubit<Set<String>> {
  GuideProgressCubit() : super(const {});
  void finish(GuideArticle article) {
    if (!isClosed && article.approved) {
      emit(Set.unmodifiable({...state, article.identity}));
    }
  }
  void reset() { if (!isClosed) emit(const {}); }
}

class GuideLearningPanel extends StatefulWidget {
  const GuideLearningPanel({super.key, required this.catalog,
    required this.canOpen, required this.onOpen, required this.progress});
  final GuideCatalog catalog;
  final bool Function(GuideTarget target) canOpen;
  final ValueChanged<GuideTarget> onOpen;
  final GuideProgressCubit progress;

  @override
  State<GuideLearningPanel> createState() => _GuideLearningPanelState();
}

class _GuideLearningPanelState extends State<GuideLearningPanel> {
  final _query = TextEditingController();
  @override
  void dispose() { _query.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final items = widget.catalog.search(language: 'en', query: _query.text);
    return BlocBuilder<GuideProgressCubit, Set<String>>(
      bloc: widget.progress,
      builder: (context, completed) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InvestorDimensionArt(InvestorDimension.learning, size: 64),
          const Text('Learning centre'),
          const Text('Local educational material, not advice or a financial forecast.'),
          TextField(controller: _query, onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Find a learning topic')),
          if (items.isEmpty)
            const Text('No reviewed articles match this view.'),
          for (final article in items)
            ExpansionTile(
              key: ValueKey(article.identity),
              title: Text(article.title),
              subtitle: Text(completed.contains(article.identity)
                ? 'Read' : 'Not marked as read'),
              children: [
                Text(article.body),
                TextButton(onPressed: () => widget.progress.finish(article),
                  child: const Text('Mark article as read')),
                if (widget.canOpen(article.target))
                  TextButton(onPressed: () {
                    if (widget.canOpen(article.target)) widget.onOpen(article.target);
                  }, child: const Text('Open related screen')),
              ],
            ),
          TextButton(onPressed: completed.isEmpty ? null : widget.progress.reset,
            child: const Text('Reset learning progress')),
        ],
      ),
    );
  }
}
