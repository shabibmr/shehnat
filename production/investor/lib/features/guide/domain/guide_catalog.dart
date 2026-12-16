/// Local educational content only. Approval is explicit per language and
/// revision; unreviewed text is never published by the reader.
enum GuideTopic { identity, wallet, contributions, shipments, settlements, demo }
enum GuideTarget { verification, wallet, explore, portfolio, profile }
enum GuideContext { verificationRequired, walletUnavailable, reviewRequired,
  progressUnavailable, settlementUnavailable, demo }

final class GuideArticle {
  const GuideArticle({required this.id, required this.revision,
    required this.language, required this.topic, required this.title,
    required this.body, required this.keywords, required this.target,
    this.approved = false});
  final String id, language, title, body;
  final int revision;
  final GuideTopic topic;
  final List<String> keywords;
  final GuideTarget target;
  final bool approved;
  String get identity => '$id:$revision:$language';
}

/// Editorial candidates only. No approval inferred from implementation
/// or from the existing application copy. Arabic content awaits review.
const guideEditorialDrafts = <GuideArticle>[
  GuideArticle(id: 'identity', revision: 1, language: 'en',
    topic: GuideTopic.identity, title: 'Identity and verification',
    body: 'Profile creation is not identity verification. Review the current published documents and follow the verification status in your account.',
    keywords: ['identity', 'verification', 'documents'], target: GuideTarget.verification),
  GuideArticle(id: 'wallet', revision: 1, language: 'en',
    topic: GuideTopic.wallet, title: 'Wallet and holds',
    body: 'Available balance, withdrawal holds and compliance holds are different recorded amounts. Request status is not proof of external payment.',
    keywords: ['balance', 'hold', 'ledger', 'payment'], target: GuideTarget.wallet),
  GuideArticle(id: 'contribution', revision: 1, language: 'en',
    topic: GuideTopic.contributions, title: 'Reviewing a contribution',
    body: 'Review the current approved terms and acknowledge the risk of capital loss. An uncertain result is not a reason to submit another contribution.',
    keywords: ['review', 'risk', 'contribution'], target: GuideTarget.explore),
  GuideArticle(id: 'shipment', revision: 1, language: 'en',
    topic: GuideTopic.shipments, title: 'Recorded shipment progress',
    body: 'A shipment stage describes recorded operations, not a settlement date or payment guarantee.',
    keywords: ['shipment', 'progress', 'stage'], target: GuideTarget.portfolio),
  GuideArticle(id: 'settlement', revision: 1, language: 'en',
    topic: GuideTopic.settlements, title: 'Posted settlement records',
    body: 'Posted internal ledger amounts are not a forecast or confirmation of external payment.',
    keywords: ['settlement', 'posted', 'return'], target: GuideTarget.portfolio),
  GuideArticle(id: 'demo', revision: 1, language: 'en',
    topic: GuideTopic.demo, title: 'Practising with the demo',
    body: 'Demo money and outcomes are synthetic, not real financial records or predictions.',
    keywords: ['demo', 'practice', 'synthetic'], target: GuideTarget.profile),
];

final class GuideCatalog {
  GuideCatalog(Iterable<GuideArticle> articles)
      : _articles = List.unmodifiable(articles) {
    if (_articles.map((a) => a.identity).toSet().length != _articles.length ||
        _articles.any((a) => a.id.isEmpty || a.revision < 1 ||
            a.title.trim().isEmpty || a.body.trim().isEmpty ||
            !const {'en', 'ar'}.contains(a.language))) {
      throw ArgumentError('Invalid local article register');
    }
  }
  final List<GuideArticle> _articles;

  List<GuideArticle> search({required String language, String query = '',
      GuideTopic? topic}) {
    // Arabic remains disabled in the application until reviewed and enabled.
    if (language != 'en') return const [];
    final words = query.toLowerCase().trim().split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return List.unmodifiable(_articles.where((article) {
      if (!article.approved || article.language != language ||
          (topic != null && article.topic != topic)) return false;
      final index = [article.title, ...article.keywords].join(' ').toLowerCase();
      return words.every(index.contains);
    }));
  }

  List<GuideArticle> contextual(GuideContext context, {required String language}) =>
      search(language: language, topic: switch (context) {
        GuideContext.verificationRequired => GuideTopic.identity,
        GuideContext.walletUnavailable => GuideTopic.wallet,
        GuideContext.reviewRequired => GuideTopic.contributions,
        GuideContext.progressUnavailable => GuideTopic.shipments,
        GuideContext.settlementUnavailable => GuideTopic.settlements,
        GuideContext.demo => GuideTopic.demo,
      });
}
