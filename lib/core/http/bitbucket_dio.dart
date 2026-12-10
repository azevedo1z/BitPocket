import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/http/api_config.dart';
import 'package:bitpocket/core/http/auth_interceptor.dart';
import 'package:bitpocket/core/http/logging_interceptor.dart';
import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:dio/dio.dart';

/// Builds the account's `Dio`. Only `RequestCoordinator` sends through it.
Dio createBitbucketDio({
  required Credentials credentials,
  required AppLogger logger,
  HttpClientAdapter? httpClientAdapter,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
    ),
  );
  if (httpClientAdapter != null) dio.httpClientAdapter = httpClientAdapter;
  dio.interceptors.addAll([
    AuthInterceptor(credentials),
    LoggingInterceptor(logger),
  ]);
  return dio;
}
