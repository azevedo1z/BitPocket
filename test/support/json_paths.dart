import 'dart:convert';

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
