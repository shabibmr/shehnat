import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/top_up/data/top_up_history.dart';

Map<String,dynamic> history({Object amount = '9007199254740993'}) => {
  'currency':'USD','initiationEnabled':false,
  'unavailableReason':'payment_provider_not_configured','hasMore':false,
  'items':[{'id':'request-1','amount_cents':amount,'currency_code':'USD',
    'status':'review','created_at':'2026-12-10T00:00:00Z','expires_at':null}],
};

void main() {
  test('recorded status guidance never equates expiry or a request credit with external finality',(){
    for(final status in ['pending','processing','review','credited','failed','expired','reversed']){
      final json=history();
      final row=(json['items'] as List).single as Map<String,dynamic>;
      row['status']=status;
      expect(TopUpHistory.fromJson(json).items.single.statusExplanation,isNotEmpty);
    }
    final json=history();
    final row=(json['items'] as List).single as Map<String,dynamic>;
    row['status']='cancelled';
    expect(()=>TopUpHistory.fromJson(json),throwsFormatException);
  });

  test('owned keyset continuation retains exact values and rejects overlapping pages', () {
    const newest='00000000-0000-4000-8000-000000000003';
    const older='00000000-0000-4000-8000-000000000002';
    Map<String,dynamic> page(String id,{bool more=false}) {
      final value=history();
      final row=(value['items'] as List).single as Map<String,dynamic>;
      return {...value,'items':[ {...row,'id':id} ],'hasMore':more,
        'nextCursor':more?id:null};
    }
    final first=TopUpHistory.fromJson(page(newest,more:true));
    expect(first.canLoadMore,isTrue);
    final result=first.append(TopUpHistory.fromJson(page(older)));
    expect(result.items.map((r)=>r.id),[newest,older]);
    expect(result.items.last.amountCents,'9007199254740993');
    expect(result.canLoadMore,isFalse);
    expect(()=>first.append(TopUpHistory.fromJson(page(newest))),throwsFormatException);
  });

  test('history rejects newer continuations, unordered ties and invalid dates', () {
    const newest = '00000000-0000-4000-8000-000000000003';
    const older = '00000000-0000-4000-8000-000000000002';
    Map<String, dynamic> row(String id, String date) => {
      'id': id, 'amount_cents': '100', 'currency_code': 'USD',
      'status': 'reversed', 'created_at': date, 'expires_at': null,
    };
    Map<String, dynamic> page(List<Map<String, dynamic>> rows, {bool more = false}) => {
      ...history(), 'items': rows, 'hasMore': more,
      'nextCursor': more ? rows.last['id'] : null,
    };
    const date = '2026-12-10T00:00:00Z';
    final first = TopUpHistory.fromJson(page([row(newest, date)], more: true));
    expect(first.append(TopUpHistory.fromJson(page([row(older, date)]))).items.length, 2);
    expect(() => first.append(TopUpHistory.fromJson(
      page([row(older, '2026-12-11T00:00:00Z')]))), throwsFormatException);
    expect(() => TopUpHistory.fromJson(page([row(older, date), row(newest, date)])),
      throwsFormatException);
    expect(() => TopUpHistory.fromJson(page([row(older, 'not-a-date')])),
      throwsFormatException);
    expect(first.append(TopUpHistory.fromJson(page([]))).canLoadMore, isFalse);
    expect(first.items.single.status, 'reversed');

    const highPrecision = '2026-12-10T00:00:00.123456Z';
    final microPage = TopUpHistory.fromJson(page([row(older, highPrecision)], more: true));
    // The older timestamp may have a larger UUID. Do not order by UUID
    // until the full database timestamp ties.
    expect(microPage.append(TopUpHistory.fromJson(page([
      row(newest, '2026-12-10T00:00:00.123455Z'),
    ]))).items.length, 2);
    expect(() => microPage.append(TopUpHistory.fromJson(page([
      row(newest, '2026-12-10T00:00:00.123457Z'),
    ]))), throwsFormatException);
    expect(() => microPage.append(TopUpHistory.fromJson(page([
      row(newest, '2026-12-10T04:00:00.123456+04:00'),
    ]))), throwsFormatException);
  });

  test('read-only request history preserves exact cents and disabled initiation', () {
    final value = TopUpHistory.fromJson(history());
    expect(value.initiationEnabled,isFalse);
    expect(value.items.single.amountCents,'9007199254740993');
    expect(value.items.single.status,'review');
    expect(() => TopUpHistory.fromJson(history(amount: 100)),throwsFormatException);
    expect(() => TopUpHistory.fromJson(history(amount: '-100')),throwsFormatException);
  });

  test('only consistent posted journal references are accepted', () {
    const credit='00000000-0000-4000-8000-000000000001';
    const reversal='00000000-0000-4000-8000-000000000002';
    Map<String,dynamic> receipt(String status, Object? c, Object? r) {
      final json=history();
      final row=(json['items'] as List).single as Map<String,dynamic>;
      row.addAll({'status':status,'credit_journal_id':c,'reversal_journal_id':r});
      return json;
    }
    expect(TopUpHistory.fromJson(receipt('credited',credit,null)).items.single.creditJournalId,credit);
    expect(TopUpHistory.fromJson(receipt('reversed',credit,reversal)).items.single.reversalJournalId,reversal);
    expect(TopUpHistory.fromJson(receipt('review',null,null)).items.single.creditJournalId,isNull);
    expect(()=>TopUpHistory.fromJson(receipt('review',credit,null)),throwsFormatException);
    expect(()=>TopUpHistory.fromJson(receipt('credited',credit,reversal)),throwsFormatException);
    expect(()=>TopUpHistory.fromJson(receipt('reversed',null,reversal)),throwsFormatException);
    expect(()=>TopUpHistory.fromJson(receipt('reversed',credit,credit)),throwsFormatException);
    expect(()=>TopUpHistory.fromJson(receipt('credited','bad',null)),throwsFormatException);
  });

  test('linked journal evidence is unique across requests and pages', () {
    const newest='00000000-0000-4000-8000-000000000003';
    const older='00000000-0000-4000-8000-000000000002';
    const credit='abcdef00-0000-4000-8000-000000000001';
    const reversal='abcdef00-0000-4000-8000-000000000002';
    Map<String,dynamic> row(String id, String journal, {String? reversed}) => {
      'id':id,'amount_cents':'100','currency_code':'USD',
      'status':reversed == null ? 'credited' : 'reversed',
      'created_at':'2026-12-10T00:00:00Z','expires_at':null,
      'credit_journal_id':journal,'reversal_journal_id':reversed,
    };
    Map<String,dynamic> page(List<Map<String,dynamic>> rows,{bool more=false}) => {
      ...history(),'items':rows,'hasMore':more,'nextCursor':more?rows.last['id']:null,
    };
    final first=TopUpHistory.fromJson(page([row(newest,credit)],more:true));
    expect(first.items.single.statusExplanation,contains('not proof of external payment'));
    final second=TopUpHistory.fromJson(page([row(older,reversal)]));
    expect(first.append(second).items.length,2);
    expect(()=>TopUpHistory.fromJson(page([row(newest,credit),row(older,credit.toUpperCase())])),throwsFormatException);
    expect(()=>first.append(TopUpHistory.fromJson(page([row(older,reversal,reversed:credit.toUpperCase())]))),throwsFormatException);
    expect(()=>TopUpHistory.fromJson(page([row(newest,credit,reversed:credit.toUpperCase())])),throwsFormatException);
    final linked=TopUpHistory.fromJson(page([row(newest,credit,reversed:reversal)]));
    expect(linked.items.single.statusExplanation,contains('posted reversal journal is linked'));
    final unlinked=TopUpHistory.fromJson(page([ {...row(newest,credit),'status':'reversed','credit_journal_id':null} ]));
    expect(unlinked.items.single.statusExplanation,contains('no reversal journal is linked'));
  });

  test('top-up history is a bearer-authenticated GET only', () async {
    final client = ApiClient(baseUrl:'https://test.invalid',token:'token',
      httpClient:MockClient((request) async {
        expect(request.method,'GET');
        expect(request.url.path,'/api/v1/me/wallet/top-ups');
        expect(request.headers['Authorization'],'Bearer token');
        return http.Response('{"currency":"USD","initiationEnabled":false,"unavailableReason":"payment_provider_not_configured","items":[],"hasMore":false}',200);
      }));
    addTearDown(client.close);
    expect(TopUpHistory.fromJson(await InvestorApi(client).topUpHistory()).items,isEmpty);
  });
}
