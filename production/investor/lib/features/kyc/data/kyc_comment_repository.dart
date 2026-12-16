import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

final _uuid=RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

final class KycReviewComment {
  const KycReviewComment(this.id,this.body,this.authoredByMe,this.createdAt);
  final String id,body;
  final bool authoredByMe;
  final DateTime createdAt;

  factory KycReviewComment.fromJson(Object? raw) {
    if(raw is! Map) {
      throw const FormatException('Invalid review comment');
    }
    final id=raw['id'],body=raw['body'],mine=raw['authoredByMe'],created=raw['createdAt'];
    final date=created is String?DateTime.tryParse(created):null;
    if(id is! String||!_uuid.hasMatch(id)||raw['visibility']!='participant'||
      body is! String||body.trim().isEmpty||body.runes.length>4000||mine is! bool||
      date==null||!date.isUtc) {
      throw const FormatException('Invalid review comment');
    }
    return KycReviewComment(id,body,mine,date);
  }
}

final class KycCommentPage {
  const KycCommentPage(this.items,this.nextBefore);
  final List<KycReviewComment> items;
  final String? nextBefore;

  factory KycCommentPage.fromJson(Map<String,dynamic> json,{String? before}) {
    final raw=json['items'],cursor=json['nextBefore'];
    if(raw is! List||raw.length>50||!json.containsKey('nextBefore')||
      (cursor!=null&&(cursor is! String||!_uuid.hasMatch(cursor)))) {
      throw const FormatException('Invalid review comment page');
    }
    final rows=raw.map(KycReviewComment.fromJson).toList(growable:false);
    String? previous=before;
    for(final row in rows) {
      if(previous!=null&&row.id.compareTo(previous)>=0) {
        throw const FormatException('Invalid review comment order');
      }
      previous=row.id;
    }
    if(cursor!=null&&(rows.length!=50||rows.last.id!=cursor)) {
      throw const FormatException('Invalid review comment cursor');
    }
    return KycCommentPage(List.unmodifiable(rows),cursor as String?);
  }
}

/// One repository instance is scoped to the current authenticated application.
/// Ownership is enforced by the existing backend route, not a client assertion.
final class KycCommentRepository {
  KycCommentRepository(this.api,this.applicationId,{required this.isCurrent});
  final InvestorApi api;
  final String applicationId;
  final bool Function() isCurrent;

  void _checkSession() {
    if(!isCurrent()) {
      throw const SessionRevoked();
    }
  }

  Future<KycCommentPage> _page({String? before}) async {
    _checkSession();
    try {
      final result=await api.applicationComments(applicationId,before:before);
      _checkSession();
      return KycCommentPage.fromJson(result,before:before);
    } catch(_) {
      _checkSession();
      rethrow;
    }
  }

  Future<KycCommentPage> load()=>_page();

  Future<KycCommentPage> more(KycCommentPage current) async {
    _checkSession();
    final cursor=current.nextBefore;
    if(cursor==null)return current;
    final page=await _page(before:cursor);
    _checkSession();
    return KycCommentPage(List.unmodifiable([...current.items,...page.items]),page.nextBefore);
  }
}
