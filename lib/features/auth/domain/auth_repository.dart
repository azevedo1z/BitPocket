import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/credentials.dart';

final class VerifiedUser {
  const new({required this.account, required this.grantedScopes});

  final Account account;

  final Set<String>? grantedScopes;
}

abstract interface class AuthRepository {
  Future<VerifiedUser> verify(Credentials credentials);

  Future<Uri?> signedInAvatar();
}
