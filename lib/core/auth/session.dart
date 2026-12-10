import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/credentials.dart';

/// A signed-in account with the credentials its requests use.
final class Session {
  const new({required this.account, required this.credentials});

  final Account account;
  final Credentials credentials;
}
