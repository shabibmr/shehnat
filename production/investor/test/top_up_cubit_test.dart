import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/top_up/presentation/top_up_cubit.dart';

const _id = '00000000-0000-4000-8000-000000000099';
const _reference = 'SN0123456789ABCDEF';

void main() {
  test('a transfer reference is not a wallet credit', () async {
    var posts = 0;
    final cubit = _cubit((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/me/wallet/top-ups');
      expect(
        request.headers['Idempotency-Key'],
        matches(RegExp(r'^[A-Za-z0-9_.:-]{1,100}$')),
      );
      posts++;
      final amount = (jsonDecode(request.body) as Map)['amountCents'];
      expect(amount, '2500');
      return _json({
        'id': _id,
        'status': 'awaiting_proof',
        'amountCents': amount,
        'paymentReference': _reference,
        'replayed': posts > 1,
      });
    });
    await cubit.requestReference('25.00');
    expect(cubit.state.receipt?.status, 'awaiting_proof');
    expect(cubit.state.receipt?.paymentReference, _reference);
    expect(cubit.state.receipt?.amountCents, '2500');
    expect(cubit.state.submissionUnconfirmed, isFalse);
    await cubit.requestReference('25.00');
    expect(posts, 1);
    await cubit.close();
  });

  test('a credited receipt stays unconfirmed', () async {
    final cubit = _cubit(
      (request) async => _json({
        'id': _id,
        'status': 'credited',
        'amountCents': '2500',
        'paymentReference': _reference,
        'replayed': false,
        'credit_journal_id': '00000000-0000-4000-8000-000000000001',
      }),
    );
    await cubit.requestReference('25.00');
    expect(cubit.state.receipt, isNull);
    expect(cubit.state.submissionUnconfirmed, isTrue);
    expect(cubit.state.message, contains('not confirmed'));
    await cubit.close();
  });

  test('a refused request shows the bounded support reference', () async {
    final cubit = _cubit(
      (request) async => http.Response(
        jsonEncode({
          'code': 'instructions_unavailable',
          'requestId': 'req-ab12',
        }),
        422,
      ),
    );
    await cubit.requestReference('25.00');
    expect(cubit.state.message, endsWith('Reference: req-ab12.'));
    await cubit.close();
  });

  test('a refused request is not an unconfirmed credit', () async {
    var posts = 0;
    final cubit = _cubit((request) async {
      posts++;
      return http.Response(
        jsonEncode({'code': 'instructions_unavailable'}),
        422,
      );
    });
    await cubit.requestReference('25.00');
    expect(cubit.state.receipt, isNull);
    expect(cubit.state.submissionUnconfirmed, isFalse);
    expect(cubit.state.message, contains('Do not send money'));
    await cubit.requestReference('25.00');
    expect(posts, 2);
    await cubit.close();
  });

  test('a lost response stays unconfirmed and is not sent again', () async {
    var posts = 0;
    final cubit = _cubit((request) async {
      posts++;
      throw TimeoutException('lost');
    });
    await cubit.requestReference('25.00');
    expect(cubit.state.receipt, isNull);
    expect(cubit.state.submissionUnconfirmed, isTrue);
    expect(cubit.state.message, contains('Refresh history'));
    await cubit.requestReference('50.00');
    expect(posts, 1);
    await cubit.close();
  });

  test('uploading proof does not credit the wallet', () async {
    var proofs = 0;
    final cubit = _cubit((request) async {
      expect(request.url.path, '/api/v1/me/wallet/top-ups/$_id/proof');
      proofs++;
      final body = jsonDecode(request.body) as Map;
      expect(body['mimeType'], 'application/pdf');
      expect(body['filename'], 'advice.pdf');
      return _json({'id': _id, 'status': 'awaiting_review', 'replayed': false});
    });
    await cubit.uploadProof(
      requestId: _id,
      filename: 'advice.pdf',
      mimeType: 'application/pdf',
      bytes: [1, 2, 3],
    );
    expect(proofs, 1);
    expect(cubit.state.message, startsWith('Proof received'));
    expect(cubit.state.submissionUnconfirmed, isFalse);
    expect(cubit.state.receipt, isNull);
    await cubit.close();
  });

  test('a proof receipt that names a journal stays unconfirmed', () async {
    final cubit = _cubit(
      (request) async => _json({
        'id': _id,
        'status': 'awaiting_review',
        'replayed': false,
        'journalId': '00000000-0000-4000-8000-000000000001',
      }),
    );
    await cubit.uploadProof(
      requestId: _id,
      filename: 'advice.pdf',
      mimeType: 'application/pdf',
      bytes: [1, 2, 3],
    );
    expect(cubit.state.submissionUnconfirmed, isTrue);
    expect(cubit.state.message, contains('not confirmed'));
    await cubit.close();
  });

  test('an unacceptable file is not uploaded', () async {
    var proofs = 0;
    final cubit = _cubit((request) async {
      proofs++;
      return _json({});
    });
    await cubit.uploadProof(
      requestId: _id,
      filename: 'notes.txt',
      mimeType: 'text/plain',
      bytes: [1],
    );
    expect(proofs, 0);
    expect(cubit.state.message, contains('PDF'));
    expect(cubit.state.submissionUnconfirmed, isFalse);
    await cubit.close();
  });
}

TopUpCubit _cubit(MockClientHandler handler) => TopUpCubit(
  InvestorApi(
    ApiClient(
      baseUrl: 'https://funding.test.invalid',
      token: 'synthetic',
      httpClient: MockClient(handler),
    ),
  ),
);

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json'},
);
