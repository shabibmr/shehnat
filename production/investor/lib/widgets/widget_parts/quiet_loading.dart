part of '../investor_feedback.dart';

/// Pages under this show nothing while reading, instead of a progress bar for
/// every section. Failures and their retry still show.
class QuietLoading extends InheritedWidget {
  const QuietLoading({super.key, required super.child});

  @override
  bool updateShouldNotify(QuietLoading oldWidget) => false;
}
