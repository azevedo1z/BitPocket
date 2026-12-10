import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:dio/dio.dart';

/// Logs method, path, status and duration of each request. Headers, query
/// strings and bodies are never logged.
class LoggingInterceptor extends Interceptor {
  new(this._logger);

  static const _stopwatchKey = 'bitpocket.stopwatch';

  final AppLogger _logger;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_stopwatchKey] = Stopwatch()..start();
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _log(response.requestOptions, '${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(err.requestOptions, '${err.response?.statusCode ?? err.type.name}');
    handler.next(err);
  }

  void _log(RequestOptions options, String outcome) {
    final stopwatch = options.extra[_stopwatchKey] as Stopwatch?;
    final elapsed = stopwatch?.elapsedMilliseconds;
    _logger.log(
      '${options.method} ${options.uri.path} -> $outcome ($elapsed ms)',
    );
  }
}
