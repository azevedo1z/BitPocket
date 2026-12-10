import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_config.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';

final class Paginated<T> {
  const new(this.items, this.next);

  final List<T> items;
  final Uri? next;
}

class PageIterator {
  const new(this._coordinator);

  final RequestCoordinator _coordinator;

  Future<Paginated<T>> page<T>(
    String pathOrNext,
    T Function(Map<String, dynamic> json) parse, {
    Map<String, Object>? query,
  }) async {
    final json = await _coordinator.getJson(pathOrNext, query: query);
    final values = json['values'];
    if (values is! List) throw const Server();
    return Paginated([
      for (final value in values) parseOrServerFailure(value, parse),
    ], _nextOf(json));
  }

  Future<List<T>> all<T>(
    String path,
    T Function(Map<String, dynamic> json) parse, {
    Map<String, Object>? query,
  }) async {
    var current = await page(path, parse, query: query);
    final items = [...current.items];
    var next = current.next;
    while (next != null) {
      current = await page(next.toString(), parse);
      items.addAll(current.items);
      next = current.next;
    }
    return items;
  }

  static Uri? _nextOf(Map<String, dynamic> json) {
    final next = json['next'];
    if (next is! String) return null;
    final uri = Uri.tryParse(next);
    if (uri == null || !ApiConfig.isApiUri(uri)) throw const Server();
    return uri;
  }
}
