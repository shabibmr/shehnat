import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_repository.dart';

void main() {
  test('upload carries exact evidence type and requires clean scanner receipt', () async {
    final client=MockClient((request) async {
      expect(request.url.path,'/api/v1/me/documents');
      expect(request.headers['authorization'],'Bearer synthetic');
      final body=jsonDecode(request.body) as Map<String,dynamic>;
      expect(body['documentType'],'photo_id');
      expect(body['mimeType'],'application/pdf');
      expect(base64Decode(body['base64'] as String),[1,2,3]);
      return http.Response('{"documentVersionId":"version","scanStatus":"clean"}',201);
    });
    final repo=KycRepository(InvestorApi(ApiClient(baseUrl:'https://example.invalid',token:'synthetic',httpClient:client)));
    final result=await repo.upload('photo_id','test.pdf',Uint8List.fromList([1,2,3]));
    expect(result.versionId,'version');
    client.close();
  });
  test('unsafe upload input never reaches the network', () async {
    final client=MockClient((_) async { fail('unexpected upload'); });
    final repo=KycRepository(InvestorApi(ApiClient(baseUrl:'https://example.invalid',httpClient:client)));
    await expectLater(repo.upload('photo_id','test.exe',Uint8List(1)),throwsArgumentError);
    await expectLater(repo.upload('photo_id','test.pdf',Uint8List(5*1024*1024+1)),throwsArgumentError);
    client.close();
  });
  test('unconfirmed scanner receipt cannot become evidence', () async {
    final client=MockClient((_) async => http.Response('{"documentVersionId":"version","scanStatus":"pending"}',201));
    final repo=KycRepository(InvestorApi(ApiClient(baseUrl:'https://example.invalid',httpClient:client)));
    await expectLater(repo.upload('photo_id','test.png',Uint8List(1)),throwsStateError);
    client.close();
  });
  test('atomic submit rejects a receipt for the wrong application', () async {
    final client=MockClient((request) async {
      expect(request.url.path,'/api/v1/me/applications/app/submit');
      expect(jsonDecode(request.body)['version'],1);
      return http.Response('{"applicationId":"other","status":"submitted","version":2}',200);
    });
    final repo=KycRepository(InvestorApi(ApiClient(baseUrl:'https://example.invalid',httpClient:client)));
    await expectLater(repo.submit('app',{'version':1}),throwsStateError);
    client.close();
  });
}
