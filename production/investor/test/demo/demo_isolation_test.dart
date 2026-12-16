import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the demo cannot reach Firebase, secure storage or the network', () {
    for (final file in Directory('lib/demo').listSync().whereType<File>()) {
      final source = file.readAsStringSync();
      for (final banned in [
        'package:firebase',
        'flutter_secure_storage',
        'http.Client()',
        'Secure',
      ]) {
        expect(
          source,
          isNot(contains(banned)),
          reason: '${file.path}: $banned',
        );
      }
    }
  });
}
