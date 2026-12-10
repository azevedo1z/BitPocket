/// Every way a Bitbucket API call can fail, as seen by the app.
sealed class ApiFailure implements Exception {
  const new();
}

/// The credentials were rejected (401).
final class Unauthorized extends ApiFailure {
  const new();
}

/// The token lacks scopes the endpoint requires (403 naming them).
final class MissingScope extends ApiFailure {
  const new(this.requiredScopes);

  final List<String> requiredScopes;
}

/// The user has no permission for the resource (403 without scope detail).
final class Forbidden extends ApiFailure {
  const new();
}

/// The resource does not exist or is not visible (404).
final class NotFound extends ApiFailure {
  const new();
}

/// The server refused the operation, e.g. a merge conflict (400, 409).
final class Rejected extends ApiFailure {
  const new(this.message);

  final String? message;
}

/// The hourly budget is spent; no request goes out before [retryAt].
final class RateLimited extends ApiFailure {
  const new(this.retryAt);

  final DateTime retryAt;
}

/// No usable connection: offline, timeout, TLS failure.
final class Network extends ApiFailure {
  const new();
}

/// The server failed or answered something the app cannot read.
final class Server extends ApiFailure {
  const new();
}
