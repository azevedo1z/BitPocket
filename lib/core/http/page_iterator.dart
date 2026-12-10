import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_config.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';

/// One page of a paginated API list.
final class Paginated<T> {
  const new(this.items, this.next);

  final List<T> items;
  final Uri? next;
}

/// Reads paginated lists by following the API's `next` links.
class PageIterator {
  const new(this._coordinator);

  final RequestCoordinator _coordinator;

  /// Fetches one page. [pathOrNext] is an API path or a previous page's next.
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

  /// Fetches every page; a failure on any page fails the whole load.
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
