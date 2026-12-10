import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_config.dart';
import 'package:dio/dio.dart';

typedef CoordinatorFactory = RequestCoordinator Function(Credentials);

typedef ByteRange = ({List<int> bytes, int start, int total});

final class RequestCancelledException implements Exception {
  const new();
}

class RequestCoordinator {
  new(
    this._dio, {
    this._clock = DateTime.now,
    int maxConcurrentRequests = ApiConfig.maxConcurrentRequests,
  }) : _permits = _Permits(maxConcurrentRequests);

  final Dio _dio;
  final Clock _clock;
  final _Permits _permits;
  final CancelToken _cancelToken = CancelToken();
  final Map<String, Future<Response<Object?>>> _inFlightGets = {};
  final StreamController<void> _unauthorized = StreamController.broadcast();
  DateTime? _retryAt;

  Stream<void> get unauthorized => _unauthorized.stream;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, Object>? query,
  }) async => _asJsonObject((await _get(path, query, ResponseType.json)).data);

  Future<({Map<String, dynamic> body, Map<String, List<String>> headers})>
  getJsonWithHeaders(String path, {Map<String, Object>? query}) async {
    final response = await _get(path, query, ResponseType.json);
    return (body: _asJsonObject(response.data), headers: response.headers.map);
  }

  Future<String> getText(String path, {Map<String, Object>? query}) async =>
      (await _get(path, query, ResponseType.plain)).data as String? ?? '';

  Future<ByteRange> getRedirectedRange(
    String path, {
    required String range,
  }) async {
    final pointer = await _send(
      'GET',
      _resolve(path, null),
      responseType: ResponseType.bytes,
      options: Options(
        followRedirects: false,
        validateStatus: (status) =>
            status != null && status < HttpStatus.badRequest,
      ),
    );
    final isRedirect = (pointer.statusCode ?? 0) >= HttpStatus.multipleChoices;
    if (!isRedirect) return _wholeBody(pointer);
    final target = Uri.tryParse(pointer.headers.value('location') ?? '');
    if (target == null || !target.isScheme('https')) throw const Server();

    final slice = await _send(
      'GET',
      target,
      responseType: ResponseType.bytes,
      options: Options(
        headers: {'range': range},
        validateStatus: (status) =>
            status != null &&
            (status < HttpStatus.multipleChoices ||
                status == HttpStatus.requestedRangeNotSatisfiable),
      ),
    );
    if (slice.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
      return (bytes: const <int>[], start: 0, total: 0);
    }
    final position = _contentRange.firstMatch(
      slice.headers.value('content-range') ?? '',
    );
    if (position == null) return _wholeBody(slice);
    return (
      bytes: _bytesOf(slice),
      start: int.parse(position.group(1)!),
      total: int.parse(position.group(2)!),
    );
  }

  static final _contentRange = RegExp(r'bytes (\d+)-\d+/(\d+)');

  static List<int> _bytesOf(Response<Object?> response) =>
      switch (response.data) {
        final List<int> bytes => bytes,
        _ => const [],
      };

  static ByteRange _wholeBody(Response<Object?> response) {
    final bytes = _bytesOf(response);
    return (bytes: bytes, start: 0, total: bytes.length);
  }

  Future<Map<String, dynamic>?> postJson(String path, {Object? body}) async {
    final data = (await _send('POST', _resolve(path, null), body: body)).data;
    return data == null || data == '' ? null : _asJsonObject(data);
  }

  Future<void> delete(String path) async {
    await _send('DELETE', _resolve(path, null));
  }

  void dispose() {
    _cancelToken.cancel();
    _inFlightGets.clear();
    unawaited(_unauthorized.close());
  }

  Future<Response<Object?>> _get(
    String path,
    Map<String, Object>? query,
    ResponseType responseType,
  ) {
    final uri = _resolve(path, query);
    final key = 'GET $uri ${responseType.name}';
    return _inFlightGets[key] ??= _sendShared(key, uri, responseType);
  }

  Future<Response<Object?>> _sendShared(
    String key,
    Uri uri,
    ResponseType responseType,
  ) async {
    try {
      return await _send('GET', uri, responseType: responseType);
    } finally {
      unawaited(_inFlightGets.remove(key));
    }
  }

  Future<Response<Object?>> _send(
    String method,
    Uri uri, {
    Object? body,
    ResponseType responseType = ResponseType.json,
    Options? options,
  }) async {
    _throwIfUnusable();
    await _permits.acquire();
    try {
      _throwIfUnusable();
      return await _dio.requestUri<Object?>(
        uri,
        data: body,
        cancelToken: _cancelToken,
        options: (options ?? Options()).copyWith(
          method: method,
          responseType: responseType,
        ),
      );
    } on DioException catch (error) {
      throw _toFailure(error);
    } finally {
      _permits.release();
    }
  }

  void _throwIfUnusable() {
    if (_cancelToken.isCancelled) throw const RequestCancelledException();
    final retryAt = _retryAt;
    if (retryAt != null && _clock().isBefore(retryAt)) {
      throw RateLimited(retryAt);
    }
  }

  static Uri _resolve(String path, Map<String, Object>? query) {
    final uri = Uri.parse(ApiConfig.baseUrl).resolve(path);
    final parameters = SplayTreeMap<String, Object>.of({
      ...uri.queryParametersAll,
      ...?query?.map((name, value) => MapEntry(name, '$value')),
    });
    return parameters.isEmpty ? uri : uri.replace(queryParameters: parameters);
  }

  static Map<String, dynamic> _asJsonObject(Object? data) =>
      data is Map<String, dynamic> ? data : throw const Server();

  Exception _toFailure(DioException error) => switch (error.type) {
    DioExceptionType.cancel => const RequestCancelledException(),
    DioExceptionType.badResponse => _fromResponse(error.response),
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.connectionError ||
    DioExceptionType.badCertificate => const Network(),
    DioExceptionType.unknown when error.error is IOException => const Network(),
    DioExceptionType.transformTimeout ||
    DioExceptionType.unknown => const Server(),
  };

  ApiFailure _fromResponse(Response<Object?>? response) {
    final data = response?.data;
    return switch (response?.statusCode) {
      HttpStatus.unauthorized
          when ApiConfig.isApiUri(response!.requestOptions.uri) =>
        _signalUnauthorized(),
      HttpStatus.forbidden => switch (data) {
        {'error': {'detail': {'required': final List<dynamic> scopes}}} =>
          MissingScope(scopes.whereType<String>().toList()),
        _ => const Forbidden(),
      },
      HttpStatus.notFound => const NotFound(),
      HttpStatus.badRequest || HttpStatus.conflict => Rejected(switch (data) {
        {'error': {'message': final String message}} => message,
        _ => null,
      }),
      HttpStatus.tooManyRequests => _closeGate(
        response!.headers.value('retry-after'),
      ),
      _ => const Server(),
    };
  }

  Unauthorized _signalUnauthorized() {
    if (!_unauthorized.isClosed) _unauthorized.add(null);
    return const Unauthorized();
  }

  RateLimited _closeGate(String? retryAfterHeader) {
    final seconds = int.tryParse(retryAfterHeader ?? '');
    final wait = seconds == null
        ? ApiConfig.defaultRetryAfter
        : Duration(seconds: seconds);
    final candidate = _clock().add(wait);
    final current = _retryAt;
    final retryAt = current != null && current.isAfter(candidate)
        ? current
        : candidate;
    _retryAt = retryAt;
    return RateLimited(retryAt);
  }
}

final class _Permits {
  new(this._available);

  int _available;
  final Queue<Completer<void>> _waiters = Queue();

  Future<void> acquire() {
    if (_available > 0) {
      _available--;
      return Future.value();
    }
    final waiter = Completer<void>();
    _waiters.add(waiter);
    return waiter.future;
  }

  void release() {
    if (_waiters.isNotEmpty) {
      _waiters.removeFirst().complete();
    } else {
      _available++;
    }
  }
}
