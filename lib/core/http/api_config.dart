abstract final class ApiConfig {
  static const origin = 'https://api.bitbucket.org';
  static const baseUrl = '$origin/2.0/';
  static const connectTimeout = Duration(seconds: 15);
  static const receiveTimeout = Duration(seconds: 30);
  static const maxConcurrentRequests = 4;
  static const maxPageLength = '100';

  static const defaultRetryAfter = Duration(seconds: 60);

  static bool isApiUri(Uri uri) =>
      (uri.isScheme('https') || uri.isScheme('http')) && uri.origin == origin;
}
