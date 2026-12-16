import 'package:shehnat_investor/l10n/experience_copy.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import '../domain/guide_catalog.dart';

/// Progress is local and contains article revision IDs only, never financial
/// state or account details. The host must scope the Cubit to the current user.
class GuideProgressCubit extends Cubit<Set<String>> {
  GuideProgressCubit() : super(const {});
  void finish(GuideArticle article) {
    if (!isClosed && article.approved && article.language == 'en' &&
        !state.contains(article.identity)) {
      emit(Set.unmodifiable({...state, article.identity}));
    }
  }
  void reset() { if (!isClosed) emit(const {}); }
}

class GuideLearningPanel extends StatefulWidget {
  const GuideLearningPanel({super.key, required this.catalog,
    required this.canOpen, required this.onOpen, required this.progress,
    this.initialContext});
  final GuideCatalog catalog;
  final bool Function(GuideTarget target) canOpen;
  final ValueChanged<GuideTarget> onOpen;
  final GuideProgressCubit progress;
  final GuideContext? initialContext;

  @override
  State<GuideLearningPanel> createState() => _GuideLearningPanelState();
}

class _GuideLearningPanelState extends State<GuideLearningPanel> {
  final _query = TextEditingController();
  bool _allTopics = false;
  GuideTopic? _selectedTopic;

  String _topicLabel(GuideTopic topic) => switch (topic) {
    GuideTopic.identity => ExperienceCopy.topicIdentity,
    GuideTopic.wallet => ExperienceCopy.topicWallet,
    GuideTopic.contributions => ExperienceCopy.topicContributions,
    GuideTopic.shipments => ExperienceCopy.topicShipments,
    GuideTopic.settlements => ExperienceCopy.topicSettlements,
    GuideTopic.demo => ExperienceCopy.topicDemo,
  };
  @override
  void dispose() { _query.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final contextual = !_allTopics && widget.initialContext != null;
    final published = widget.catalog.search(language: 'en');
    final topics = GuideTopic.values.where(
      (topic) => published.any((article) => article.topic == topic),
    ).toList();
    final selected = topics.contains(_selectedTopic) ? _selectedTopic : null;
    final matching = widget.catalog.search(language: 'en', query: _query.text,
      topic: contextual ? null : selected);
    final items = contextual ? matching.where((article) => widget.catalog
        .contextual(widget.initialContext!, language: 'en').contains(article)).toList()
        : matching;
    return BlocBuilder<GuideProgressCubit, Set<String>>(
      bloc: widget.progress,
      builder: (context, completed) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InvestorDimensionArt(InvestorDimension.learning, size: 64),
          const Text(ExperienceCopy.learningCentre),
          const Text(ExperienceCopy.educationScope),
          TextField(controller: _query, onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: ExperienceCopy.findTopic)),
          if (contextual)
            TextButton(onPressed: () => setState(() => _allTopics = true),
              child: const Text(ExperienceCopy.browseTopics)),
          if (!contextual && topics.length > 1)
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(label: const Text(ExperienceCopy.allTopics),
                selected: selected == null,
                onSelected: (_) => setState(() => _selectedTopic = null)),
              for (final topic in topics)
                ChoiceChip(label: Text(_topicLabel(topic)),
                  selected: selected == topic,
                  onSelected: (_) => setState(() => _selectedTopic = topic)),
            ]),
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(items.isEmpty
                ? ExperienceCopy.noReviewed
                : ExperienceCopy.reviewedArticleCount(items.length)),
          ),
          for (final article in items)
            ExpansionTile(
              key: ValueKey(article.identity),
              title: Text(article.title),
              subtitle: Text(completed.contains(article.identity)
                ? ExperienceCopy.articleRead : ExperienceCopy.articleNotRead),
              children: [
                Text(article.body),
                TextButton(onPressed: () => widget.progress.finish(article),
                  child: const Text(ExperienceCopy.markArticle)),
                if (widget.canOpen(article.target))
                  TextButton(onPressed: () {
                    if (widget.canOpen(article.target)) widget.onOpen(article.target);
                  }, child: const Text(ExperienceCopy.relatedScreen)),
              ],
            ),
          TextButton(onPressed: completed.isEmpty ? null : widget.progress.reset,
            child: const Text(ExperienceCopy.resetLearning)),
        ],
      ),
    );
  }
}
