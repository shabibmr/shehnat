import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';

void main() {
  test('only bounded correlation IDs are displayed', () {
    expect(safeSupportReference(ApiException(503,'unavailable',requestId:'req-ab12')),
      ' Reference: req-ab12.');
    expect(safeSupportReference(ApiException(503,'unavailable',requestId:'<script>')),isEmpty);
    expect(safeSupportReference(ApiException(503,'unavailable',requestId:'private@example.invalid')),isEmpty);
    expect(safeSupportReference(StateError('sensitive')),isEmpty);
  });
}
