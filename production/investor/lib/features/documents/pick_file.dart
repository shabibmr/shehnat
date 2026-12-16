import 'package:file_selector/file_selector.dart';

/// Replaceable so the demo never opens the user's own files.
typedef PickFile = Future<XFile?> Function({
  List<XTypeGroup> acceptedTypeGroups,
});
