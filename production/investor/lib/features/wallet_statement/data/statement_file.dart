
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:share_plus/share_plus.dart';

/// Hands a downloaded statement to the investor. Phones have no save dialog, so
/// they get the share sheet; the web downloads and desktops ask where to save.
/// [origin] is where an iPad's share sheet points.
Future<void> saveStatementFile(
  List<int> bytes, {
  required String name,
  required String format,
  Rect? origin,
  Future<void> Function(ShareParams)? share,
}) async {
  final file = XFile.fromData(
    Uint8List.fromList(bytes),
    mimeType: format == 'pdf' ? 'application/pdf' : 'text/csv',
    name: name,
  );
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    final params = ShareParams(
      files: [file],
      // A file made from bytes otherwise loses its name.
      fileNameOverrides: [name],
      sharePositionOrigin: origin,
    );
    await (share?.call(params) ?? SharePlus.instance.share(params));
    return;
  }
  final location = await getSaveLocation(suggestedName: name);
  if (location == null) return;
  await file.saveTo(location.path);
}
