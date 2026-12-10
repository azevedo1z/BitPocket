import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/http/api_config.dart';
import 'package:dio/dio.dart';

/// Adds the account's credentials to requests for the API host only, so a
/// redirect to another host (e.g. a signed log URL) never receives them.
class AuthInterceptor extends Interceptor {
  new(Credentials credentials)
    : _authorization = credentials.basicAuthorization;

  final String _authorization;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (ApiConfig.isApiUri(options.uri)) {
      options.headers['Authorization'] = _authorization;
    }
    handler.next(options);
  }
}
