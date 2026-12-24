import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Dart lets one mixin silently replace another's member, so two text files
  // using one name would show the wrong words with no error.
  test('no two text files define the same name', () {
    final entry = File('lib/l10n/investor_strings.dart').readAsStringSync();
    final files = RegExp(
      r"^import '(\w+_strings\.dart)';",
      multiLine: true,
    ).allMatches(entry).map((m) => m[1]!).toList();
    expect(files, contains('common_strings.dart'));

    final member = RegExp(
      r'^  (?!return\b)[\w<>?]+ (?:get )?(\w+)\s*(?:=>|\(|\{|$)',
      multiLine: true,
    );
    final definedIn = <String, List<String>>{};
    for (final file in files) {
      final names = member
          .allMatches(File('lib/l10n/$file').readAsStringSync())
          .map((m) => m[1]!)
          .toList();
      expect(names, isNotEmpty, reason: file);
      for (final name in names) {
        definedIn.putIfAbsent(name, () => []).add(file);
      }
    }

    expect({
      for (final entry in definedIn.entries)
        if (entry.value.length > 1) entry.key: entry.value,
    }, isEmpty);
  });
}
