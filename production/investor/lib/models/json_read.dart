import 'package:shehnat_investor/money.dart';

String reqString(Map<String, dynamic> json, String key) {
  final value = _present(json, key);
  if (value is! String) throw FormatException('expected string', key);
  return value;
}

String? optString(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return reqString(json, key);
}

int reqInt(Map<String, dynamic> json, String key) {
  final value = _present(json, key);
  if (value is! int) throw FormatException('expected integer', key);
  return value;
}

bool reqBool(Map<String, dynamic> json, String key) {
  final value = _present(json, key);
  if (value is! bool) throw FormatException('expected boolean', key);
  return value;
}

/// Integer cent strings only. A JSON number is rejected so a large amount
/// cannot be narrowed through a double.
String reqCents(Map<String, dynamic> json, String key) {
  final value = reqString(json, key);
  usdEditableAmountFromCents(value);
  return value;
}

String reqDecimal(Map<String, dynamic> json, String key) {
  final value = reqString(json, key);
  if (!RegExp(r'^[0-9]+(\.[0-9]+)?$').hasMatch(value)) {
    throw FormatException('expected decimal', key);
  }
  return value;
}

List<String> reqStringList(Map<String, dynamic> json, String key) {
  final value = _present(json, key);
  if (value is! List || value.any((item) => item is! String)) {
    throw FormatException('expected string list', key);
  }
  return [for (final item in value) item as String];
}

List<T> reqItems<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic> json) read,
) {
  final value = _present(json, 'items');
  if (value is! List) throw FormatException('expected list', 'items');
  return [for (final item in value) read(asMap(item))];
}

Map<String, dynamic> asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  throw FormatException('expected object');
}

Object? _present(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key)) throw FormatException('missing field', key);
  return json[key];
}
