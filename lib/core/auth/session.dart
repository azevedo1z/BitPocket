import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/credentials.dart';

final class Session {
  const new({required this.account, required this.credentials});

  final Account account;
  final Credentials credentials;
}
