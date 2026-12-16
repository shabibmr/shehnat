import 'package:shehnat_investor/l10n/experience_copy.dart';
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import '../domain/guide_catalog.dart';
import 'guide_learning_panel.dart';

/// Router-owned ephemeral progress survives navigation but not replacement
/// of the authenticated session. Real and demo routers never share it.
class GuideSessionProgress {
  Object? _owner;
  GuideProgressCubit? _progress;

  void retainOnly(Object? owner) {
    if (owner != null && identical(owner, _owner)) return;
    final old = _progress;
    _owner = null;
    _progress = null;
    if (old != null) unawaited(old.close());
  }

  GuideProgressCubit forSession(Object owner) {
    retainOnly(owner);
    _owner = owner;
    return _progress ??= GuideProgressCubit();
  }
}

GuideContext? guideContextFromName(String? name) {
  for (final item in GuideContext.values) {
    if (item.name == name) return item;
  }
  return null;
}

String guideTargetPath(GuideTarget target) => switch (target) {
  GuideTarget.verification => '/kyc/status',
  GuideTarget.wallet => '/wallet',
  GuideTarget.explore => '/shipments',
  GuideTarget.portfolio => '/portfolio',
  GuideTarget.profile => '/profile',
};

class GuidePage extends StatefulWidget {
  const GuidePage({super.key, this.progressScope, this.contextName});
  final GuideSessionProgress? progressScope;
  final String? contextName;

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  final _localScope = GuideSessionProgress();
  final _catalog = GuideCatalog(guideEditorialDrafts);

  @override
  void dispose() {
    _localScope.retainOnly(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final scope = widget.progressScope ?? _localScope;
    // Rebuild on access refresh; recheck live permission at link activation.
    context.watch<AccessBloc>();
    if (session is! AuthAuthenticated || !auth.isCurrentSession(session.account)) {
      scope.retainOnly(null);
      return const ScaffoldPage(screenId: 'UX-GUIDE', title: ExperienceCopy.guideTitle,
        purpose: ExperienceCopy.signIn);
    }
    final progress = scope.forSession(session.account);
    bool canOpen(GuideTarget target) {
      if (!auth.isCurrentSession(session.account)) return false;
      final access = context.read<AccessBloc>().state;
      return switch (target) {
        GuideTarget.verification || GuideTarget.profile => true,
        _ => access is AccessReady && access.active,
      };
    }
    return ScaffoldPage(screenId: 'UX-GUIDE', title: ExperienceCopy.guideTitle,
      purpose: ExperienceCopy.guidePurpose,
      children: [
        GuideLearningPanel(
          key: ValueKey((session.account, widget.contextName)),
          catalog: _catalog,
          progress: progress,
          initialContext: guideContextFromName(widget.contextName),
          canOpen: canOpen,
          onOpen: (target) {
            if (canOpen(target)) context.go(guideTargetPath(target));
          },
        ),
      ],
    );
  }
}
