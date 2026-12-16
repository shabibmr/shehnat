/// The server supplies the exact published text and immutable document IDs.
final class LegalDocument {
  const LegalDocument({required this.id, required this.code, required this.title,
    required this.body, required this.revision, required this.accepted});
  final String id, code, title, body;
  final int revision;
  final bool accepted;

  factory LegalDocument.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final code = json['code'] as String;
    final title = json['title'] as String;
    final body = json['body'] as String;
    final revision = json['revision'] as int;
    final accepted = json['accepted'] as bool;
    if (id.trim().isEmpty || title.trim().isEmpty || body.trim().isEmpty ||
        revision < 1 || json['locale'] != 'en') {
      throw const FormatException('Invalid legal document');
    }
    return LegalDocument(id: id, code: code, title: title, body: body,
        revision: revision, accepted: accepted);
  }
}

final class LegalDocuments {
  const LegalDocuments(this.items, this.ready);
  final List<LegalDocument> items;
  final bool ready;
  factory LegalDocuments.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List).map((item) =>
      LegalDocument.fromJson(Map<String, dynamic>.from(item as Map))).toList(growable: false);
    final codes = items.map((d) => d.code).toSet();
    final ids = items.map((d) => d.id).toSet();
    return LegalDocuments(List.unmodifiable(items),
      json['ready'] == true && items.length == 2 && ids.length == 2 &&
      codes.containsAll({'terms_of_service', 'privacy_notice'}));
  }
  bool get accepted => ready && items.every((d) => d.accepted);
}
