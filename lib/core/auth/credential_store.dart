import 'package:bitpocket/core/auth/session.dart';

/// Keeps the session in Keystore-backed storage, never anywhere else (A3).
abstract interface class CredentialStore {
  /// The saved session, or null when signed out or unreadable.
  Future<Session?> read();

  Future<void> save(Session session);

  /// Ends the session after a 401 but keeps the email to prefill login.
  Future<void> forgetToken();

  /// Forgets everything, including the email (logout).
  Future<void> deleteAll();

  Future<String?> rememberedEmail();
}
