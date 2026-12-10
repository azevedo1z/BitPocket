sealed class ApiFailure implements Exception {
  const new();
}

final class Unauthorized extends ApiFailure {
  const new();
}

final class MissingScope extends ApiFailure {
  const new(this.requiredScopes);

  final List<String> requiredScopes;
}

final class Forbidden extends ApiFailure {
  const new();
}

final class NotFound extends ApiFailure {
  const new();
}

final class Rejected extends ApiFailure {
  const new(this.message);

  final String? message;
}

final class RateLimited extends ApiFailure {
  const new(this.retryAt);

  final DateTime retryAt;
}

final class Network extends ApiFailure {
  const new();
}

final class Server extends ApiFailure {
  const new();
}
