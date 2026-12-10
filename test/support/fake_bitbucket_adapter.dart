import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef FakeHandler = FutureOr<FakeResponse> Function(RequestOptions request);

final class FakeResponse {
  const new _(this.status, this.body, this.headers);

  factory json(
    Object? body, {
    int status = 200,
    Map<String, String> headers = const {},
  }) => FakeResponse._(status, jsonEncode(body), {
    Headers.contentTypeHeader: Headers.jsonContentType,
    ...headers,
  });

  factory text(
    String body, {
    int status = 200,
    Map<String, String> headers = const {},
  }) => FakeResponse._(status, body, {
    Headers.contentTypeHeader: 'text/plain',
    ...headers,
  });

  factory malformedJson() => const FakeResponse._(200, '{"values": [', {
    Headers.contentTypeHeader: Headers.jsonContentType,
  });

  factory empty(int status, {Map<String, String> headers = const {}}) =>
      FakeResponse._(status, '', headers);

  final int status;
  final String body;
  final Map<String, String> headers;

  FakeResponse selecting(String? fields) {
    final isJson =
        headers[Headers.contentTypeHeader] == Headers.jsonContentType;
    if (fields == null || !isJson || status >= 300) return this;
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return this;
    }
    final selection = _Selection.parse(fields);
    return FakeResponse._(status, jsonEncode(selection.apply(json)), headers);
  }

  ResponseBody toResponseBody() => ResponseBody.fromString(
    body,
    status,
    headers: headers.map((name, value) => MapEntry(name, [value])),
  );
}

final class _Selection {
  new() : _children = {};

  factory parse(String fields) {
    final root = _Selection();
    for (final path in fields.split(',')) {
      var node = root;
      for (final name in path.trim().split('.')) {
        node = node._children.putIfAbsent(name, _Selection.new);
      }
    }
    return root;
  }

  final Map<String, _Selection> _children;

  Object? apply(Object? json) => switch (json) {
    _ when _children.isEmpty => json,
    final List<dynamic> items => [for (final item in items) apply(item)],
    final Map<String, dynamic> object => {
      for (final MapEntry(key: name, value: child) in _children.entries)
        if (object.containsKey(name)) name: child.apply(object[name]),
    },
    _ => json,
  };
}

final class FakeBitbucketAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  final List<String> unmatched = [];
  final Map<String, FakeHandler> _routes = {};
  int _inFlight = 0;
  int peakConcurrency = 0;

  void on(String method, String url, FakeHandler handler) {
    _routes[_key(method, _absolute(url))] = handler;
  }

  void onJson(String method, String url, Object? body) =>
      on(method, url, (_) => FakeResponse.json(body));

  Completer<FakeResponse> hold(String method, String url) {
    final completer = Completer<FakeResponse>();
    on(method, url, (_) => completer.future);
    return completer;
  }

  int countOf(String method, String url) {
    final key = _key(method, _absolute(url));
    return requests.where((r) => _key(r.method, r.uri) == key).length;
  }

  static DioException networkError(RequestOptions request) =>
      DioException.connectionError(
        requestOptions: request,
        reason: 'scripted network failure',
      );

  static DioException timeout(RequestOptions request) =>
      DioException.receiveTimeout(
        timeout: const Duration(seconds: 1),
        requestOptions: request,
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    _inFlight++;
    peakConcurrency = max(peakConcurrency, _inFlight);
    try {
      final handler = _routes[_key(options.method, options.uri)];
      if (handler == null) {
        unmatched.add('${options.method} ${options.uri}');
        throw StateError('No fake route for ${options.method} ${options.uri}');
      }
      final response = await handler(options);
      return response
          .selecting(options.uri.queryParameters['fields'])
          .toResponseBody();
    } finally {
      _inFlight--;
    }
  }

  @override
  void close({bool force = false}) {}

  static Uri _absolute(String url) =>
      Uri.parse('https://api.bitbucket.org/2.0/').resolve(url);

  static String _key(String method, Uri uri) {
    final query = SplayTreeMap.of(uri.queryParametersAll);
    final normalized = uri.replace(
      queryParameters: query.isEmpty ? null : query,
    );
    return '${method.toUpperCase()} $normalized';
  }
}
