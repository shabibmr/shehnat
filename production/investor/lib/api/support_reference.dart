import 'api_client.dart';

/// Display only bounded server-generated correlation identifiers, never raw errors.
String safeSupportReference(Object error) {
  if (error is! ApiException) return '';
  final id = error.requestId;
  if (id == null || id.length > 64 ||
      !RegExp(r'^(?:req-[0-9a-zA-Z]+|[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})$').hasMatch(id)) {
    return '';
  }
  return ' Reference: $id.';
}
