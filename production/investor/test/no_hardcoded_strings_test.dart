import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// B12-17: user-facing copy lives in `InvestorStrings`. Widgets and cubits
/// must not carry English literals in text, label, title, message or tooltip.
final _literal = RegExp(
  r"(?:\b(?:Text|SelectableText)\(\s*|\b(?:label|title|message|lead|labelText|helperText|hintText|tooltip|subtitle)\s*:\s*)'[A-Z][a-z][^']*\s[^']*'",
);

void main() {
  test('no hardcoded user-facing English outside InvestorStrings', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('l10n/')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_literal.hasMatch(lines[i])) {
          offenders.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
