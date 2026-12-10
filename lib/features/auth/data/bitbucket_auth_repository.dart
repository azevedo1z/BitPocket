import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/features/auth/data/user_dto.dart';
import 'package:bitpocket/features/auth/domain/auth_repository.dart';

class BitbucketAuthRepository implements AuthRepository {
  const new(this._coordinatorFor);

  static const _scopesHeader = 'x-oauth-scopes';

  final CoordinatorFactory _coordinatorFor;

  @override
  Future<VerifiedUser> verify(Credentials credentials) async {
    // A throwaway coordinator: nobody listens to its 401s, so a wrong token
    // does not sign anyone out.
    final coordinator = _coordinatorFor(credentials);
    try {
      final response = await coordinator.getJsonWithHeaders('user');
      final user = parseOrServerFailure(response.body, UserDto.fromJson);
      return VerifiedUser(
        account: user.toAccount(),
        grantedScopes: _scopes(response.headers[_scopesHeader]),
      );
    } finally {
      coordinator.dispose();
    }
  }

  static Set<String>? _scopes(List<String>? header) => header
      ?.expand((value) => value.split(','))
      .map((scope) => scope.trim())
      .where((scope) => scope.isNotEmpty)
      .toSet();
}
