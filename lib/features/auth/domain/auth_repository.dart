import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/credentials.dart';

/// The result of checking credentials against the API.
final class VerifiedUser {
  const new({required this.account, required this.grantedScopes});

  final Account account;

  /// The token's scopes as reported by the API, or null if not reported.
  final Set<String>? grantedScopes;
}

abstract interface class AuthRepository {
  /// Checks [credentials] with one request to the current-user endpoint.
  Future<VerifiedUser> verify(Credentials credentials);
}
