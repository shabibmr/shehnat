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
  test('read-only request history preserves exact cents and disabled initiation', () {
    final value = TopUpHistory.fromJson(history());
    expect(value.initiationEnabled,isFalse);
    expect(value.items.single.amountCents,'9007199254740993');
    expect(value.items.single.status,'review');
    expect(() => TopUpHistory.fromJson(history(amount: 100)),throwsFormatException);
    expect(() => TopUpHistory.fromJson(history(amount: '-100')),throwsFormatException);
  });

  test('paging requires an advertised offset and preserves exact records',(){
    final legacy=TopUpHistory.fromJson({...history(),'hasMore':true});
    expect(legacy.canLoadMore,isFalse);
    final first=TopUpHistory.fromJson({...history(),'hasMore':true,'nextOffset':1});
    final next=TopUpHistory.fromJson(history());
    expect(first.canLoadMore,isTrue);
    expect(first.append(next).items.single.amountCents,'9007199254740993');
    expect(first.append(next).canLoadMore,isFalse);
    expect(()=>first.append(first),throwsFormatException);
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
