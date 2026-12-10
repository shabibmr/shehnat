import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

class ShehnatInvestorApp extends ConsumerWidget {
  const ShehnatInvestorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Shehnat',
      theme: shehnatTheme(),
      routerConfig: router,
    );
  }
}
