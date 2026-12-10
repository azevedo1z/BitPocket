import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/features/auth/data/user_dto.dart';
import 'package:bitpocket/features/auth/domain/auth_repository.dart';

class BitbucketAuthRepository implements AuthRepository {
  const new(this._coordinatorFor, this._signedInCoordinator);

  static const _userPath = 'user';
  static const _scopesHeader = 'x-oauth-scopes';

  final CoordinatorFactory _coordinatorFor;
  final RequestCoordinator Function() _signedInCoordinator;

  @override
  Future<VerifiedUser> verify(Credentials credentials) async {
    final coordinator = _coordinatorFor(credentials);
    try {
      final response = await coordinator.getJsonWithHeaders(_userPath);
      final user = parseOrServerFailure(response.body, UserDto.fromJson);
      return VerifiedUser(
        account: user.toAccount(),
        grantedScopes: _scopes(response.headers[_scopesHeader]),
      );
    } finally {
      coordinator.dispose();
    }
  }

  @override
  Future<Uri?> signedInAvatar() async {
    final user = await _signedInCoordinator().getJson(
      _userPath,
      query: {'fields': userAvatarFields},
    );
    return parseOrServerFailure(user, UserAvatarDto.fromJson).links?.avatarUri;
  }

  static Set<String>? _scopes(List<String>? header) => header
      ?.expand((value) => value.split(','))
      .map((scope) => scope.trim())
      .where((scope) => scope.isNotEmpty)
      .toSet();
}
