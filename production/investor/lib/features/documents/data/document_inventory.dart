import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/models/records.dart';

/// Metadata only: the server's owner-scoped endpoint has no download contract.
final class DocumentInventory {
  DocumentInventory.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(PartyDocument.listFromJson(json)) {
    final ids=<String>{};
    if(items.length>limit) {
      throw const FormatException('Invalid document inventory size');
    }
    for(final item in items) {
      if(!_uuid.hasMatch(item.id)||!ids.add(item.id.toLowerCase())||
          item.documentType.trim().isEmpty||item.status.trim().isEmpty||
          DateTime.tryParse(item.createdAt)?.isUtc!=true) {
        throw const FormatException('Invalid document metadata');
      }
    }
  }
  static const limit=100;
  static final _uuid=RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  final List<PartyDocument> items;
  bool get mayBeTruncated=>items.length==limit;
  List<String> get categories=>items.map((item)=>item.documentType).toSet().toList()..sort();
  List<PartyDocument> matching(String? category)=>List.unmodifiable(
    items.where((item)=>category==null||item.documentType==category));
  static Future<DocumentInventory> load(InvestorApi api,{required bool Function() current}) async {
    if(!current())throw const SessionRevoked();
    final json=await api.documents();
    if(!current())throw const SessionRevoked();
    return DocumentInventory.fromJson(json);
  }
}
