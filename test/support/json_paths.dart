import 'dart:convert';

/// A deep copy of [json] without the key at [path], as an API that leaves
/// an optional field out. The path is written like a `fields` selector:
/// `values.inline.to` removes `to` from the `inline` of every item of
/// `values`.
///
/// Throws when no object had the key: the payload would be unchanged and
/// the test using it would prove nothing.
Map<String, dynamic> withoutKey(Map<String, dynamic> json, String path) {
  final copy = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
  if (!_remove(copy, path.split('.'))) {
    throw ArgumentError.value(path, 'path', 'No such key in the payload');
  }
  return copy;
}

bool _remove(Object? json, List<String> path) {
  if (json is List<dynamic>) {
    var removed = false;
    for (final item in json) {
      removed = _remove(item, path) || removed;
    }
    return removed;
  }
  if (json is! Map<String, dynamic>) return false;
  if (path.length > 1) return _remove(json[path.first], path.sublist(1));
  final hadKey = json.containsKey(path.single);
  json.remove(path.single);
  return hadKey;
}
