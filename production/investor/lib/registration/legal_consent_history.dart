import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

final _uuid=RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
final _hash=RegExp(r'^[0-9a-f]{64}$');

final class LegalConsentReceipt {
  const LegalConsentReceipt(this.id,this.documentId,this.code,this.locale,this.revision,this.contentHash,this.acceptedAt);
  final String id,documentId,code,locale,contentHash;
  final int revision;
  final DateTime acceptedAt;

  factory LegalConsentReceipt.fromJson(Map<String,dynamic> json) {
    final id=json['id'],documentId=json['legalDocumentId'],code=json['code'],locale=json['locale'],
      revision=json['revision'],hash=json['contentHash'],acceptedAt=json['acceptedAt'];
    final date=acceptedAt is String?DateTime.tryParse(acceptedAt):null;
    if(id is! String||!_uuid.hasMatch(id)||documentId is! String||!_uuid.hasMatch(documentId)||
      code is! String||code.trim().isEmpty||locale is! String||locale.trim().isEmpty||
      revision is! int||revision<1||hash is! String||!_hash.hasMatch(hash)||date==null||!date.isUtc) {
      throw const FormatException('Invalid consent receipt');
    }
    return LegalConsentReceipt(id.toLowerCase(),documentId,code,locale,revision,hash,date);
  }
}

final class LegalConsentHistory {
  const LegalConsentHistory(this.items,this.nextBefore);
  final List<LegalConsentReceipt> items;
  final String? nextBefore;

  factory LegalConsentHistory.fromJson(Map<String,dynamic> json,{String? before}) {
    final raw=json['items'],cursor=json['nextBefore'];
    if(raw is! List||raw.length>50||!json.containsKey('nextBefore')||
      (cursor!=null&&(cursor is! String||!_uuid.hasMatch(cursor)))) {
      throw const FormatException('Invalid consent page');
    }
    final rows=raw.map((item)=>LegalConsentReceipt.fromJson(Map<String,dynamic>.from(item as Map))).toList();
    String? previous=before;
    for(final row in rows) {
      if(previous!=null&&row.id.compareTo(previous.toLowerCase())>=0) {
        throw const FormatException('Invalid consent order');
      }
      previous=row.id;
    }
    if(cursor!=null&&(rows.length!=50||rows.last.id!=cursor.toString().toLowerCase())) {
      throw const FormatException('Invalid consent cursor');
    }
    return LegalConsentHistory(List.unmodifiable(rows),cursor?.toString().toLowerCase());
  }

  static Future<LegalConsentHistory> load(InvestorApi api) async =>
    LegalConsentHistory.fromJson(await api.legalConsentHistory());

  Future<LegalConsentHistory> more(InvestorApi api) async {
    final cursor=nextBefore;
    if(cursor==null)return this;
    final page=LegalConsentHistory.fromJson(await api.legalConsentHistory(before:cursor),before:cursor);
    return LegalConsentHistory(List.unmodifiable([...items,...page.items]),page.nextBefore);
  }
}

/// Historical receipts are immutable metadata, not copies of retired legal text.
class LegalConsentHistoryView extends StatelessWidget {
  const LegalConsentHistoryView({super.key,required this.api});
  final InvestorApi api;
  @override
  Widget build(BuildContext context)=>BlocProvider<ReadBloc<LegalConsentHistory>>(
    create:(_)=>ReadBloc<LegalConsentHistory>(()=>LegalConsentHistory.load(api),loadMore:(history)=>history.more(api))
      ..add(const ReadRequested()),
    child:BlocBuilder<ReadBloc<LegalConsentHistory>,ReadState<LegalConsentHistory>>(
      builder:(context,state)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('Accepted legal document history',style:Theme.of(context).textTheme.titleLarge),
        const Text('Acceptance receipts identify the exact revision. Historical document text is not available here.'),
        switch(state){
          ReadLoading<LegalConsentHistory>()=>const LinearProgressIndicator(),
          ReadFailed<LegalConsentHistory>()=>const Text('Unable to load consent history.'),
          ReadReady<LegalConsentHistory>(:final value,:final loadingMore,:final pageError)=>Column(
            crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              if(value.items.isEmpty)const Text('No recorded acceptance receipts.'),
              for(final receipt in value.items)
                ExpansionTile(title:Text('${receipt.code} — revision ${receipt.revision}'),
                  subtitle:Text('Accepted ${receipt.acceptedAt.toUtc().toIso8601String()} UTC'),
                  children:[SelectableText('Document ID: ${receipt.documentId}\nReceipt ID: ${receipt.id}\nLocale: ${receipt.locale}\nContent hash: ${receipt.contentHash}')]),
              if(pageError!=null)const Text('Unable to load more receipts. Retry or refresh.'),
              if(loadingMore)const LinearProgressIndicator(),
              if(value.nextBefore!=null)TextButton(onPressed:loadingMore?null:()=>context.read<ReadBloc<LegalConsentHistory>>().add(const ReadMoreRequested()),child:const Text('Load more acceptance receipts')),
            ]),
        },
        TextButton(onPressed:()=>context.read<ReadBloc<LegalConsentHistory>>().add(const ReadRequested()),child:const Text('Refresh consent history')),
      ]),
    ),
  );
}
