import 'package:bitpocket/core/auth/session.dart';

abstract interface class CredentialStore {
  Future<Session?> read();

  Future<void> save(Session session);

  Future<void> deleteAllButEmail();

  Future<void> deleteAll();

  Future<String?> rememberedEmail();
}
