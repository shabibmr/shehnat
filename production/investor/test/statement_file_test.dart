import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shehnat_investor/features/wallet_statement/data/statement_file.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('$platform shares the statement under its file name', () async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final shared = <ShareParams>[];
      await saveStatementFile(
        [1, 2, 3],
        name: 'statement.pdf',
        format: 'pdf',
        share: (params) async => shared.add(params),
      );
      expect(shared.single.fileNameOverrides, ['statement.pdf']);
      expect(shared.single.files!.single.mimeType, 'application/pdf');
      expect(await shared.single.files!.single.readAsBytes(), [1, 2, 3]);
    });
  }
}
