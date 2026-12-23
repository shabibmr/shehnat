import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Route screens and bootstrap widgets are not shareable component classes.
/// Keep the exemptions exact: a new public widget in these files still fails.
const _routeAndBootstrap = <String, Set<String>>{
  'lib/startup.dart': {'InvestorStartup', 'InvestorConfigurationError'},
  'lib/demo/demo_app.dart': {'DemoRoot', 'DemoApp'},
  'lib/screens/auth_pages.dart': {'WelcomePage', 'LoginPage', 'RegisterPage'},
  'lib/screens/investor_pages.dart': {'KycStatusPage', 'ProfilePage'},
  'lib/features/equity/presentation/equity_pages.dart': {
    'EquityPage',
    'TreasuryProfitPage',
    'EquityCapitalPage',
  },
};

void main() {
  test('shareable public widget declarations occupy separate Dart files', () {
    // Direct Flutter widget declarations; private helpers and State classes
    // intentionally do not count. This is a source guard, not an AST audit.
    final declaration = RegExp(
      r'^\s*(?:(?:abstract|base|final|sealed|interface)\s+)*class\s+'
      r'([A-Z]\w*)\s*(?:<[^>]+>\s*)?extends\s+'
      r'(?:Widget|StatelessWidget|StatefulWidget|InheritedWidget|'
      r'InheritedModel|InheritedNotifier|ProxyWidget|RenderObjectWidget|'
      r'SingleChildRenderObjectWidget|MultiChildRenderObjectWidget)\b',
      multiLine: true,
    );

    final offenders = <String>[];
    var checked = 0;
    for (final root in ['lib', '../packages/shehnat_ui/lib']) {
      for (final file in Directory(root).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final names = declaration
            .allMatches(file.readAsStringSync())
            .map((match) => match.group(1)!)
            .toSet();
        checked += names.length;
        final exempt = _routeAndBootstrap[file.path] ?? const <String>{};
        final reusable = names.difference(exempt);
        if (reusable.length > 1 || (exempt.isNotEmpty && reusable.isNotEmpty)) {
          offenders.add('${file.path}: ${names.join(', ')}');
        }
      }
    }

    expect(checked, greaterThan(100), reason: 'Audit both production trees.');
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
