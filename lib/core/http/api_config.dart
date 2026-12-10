/// Fixed facts about the Bitbucket Cloud API and how the app uses it.
abstract final class ApiConfig {
  static const origin = 'https://api.bitbucket.org';
  static const baseUrl = '$origin/2.0/';
  static const connectTimeout = Duration(seconds: 15);
  static const receiveTimeout = Duration(seconds: 30);
  static const maxConcurrentRequests = 4;

  /// Wait after a 429 that carries no Retry-After header.
  static const defaultRetryAfter = Duration(seconds: 60);

  /// False for relative and non-web URIs (`Uri.origin` would throw).
  static bool isApiUri(Uri uri) =>
      (uri.isScheme('https') || uri.isScheme('http')) && uri.origin == origin;
}
