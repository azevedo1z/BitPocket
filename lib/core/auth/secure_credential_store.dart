import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/credential_store.dart';
import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureCredentialStore implements CredentialStore {
  new(this._storage, this._logger);

  static const _email = 'email';
  static const _apiToken = 'apiToken';
  static const _accountUuid = 'account.uuid';
  static const _accountName = 'account.displayName';

  final FlutterSecureStorage _storage;
  final AppLogger _logger;

  @override
  Future<Session?> read() async {
    final Map<String, String> values;
    try {
      values = await _storage.readAll();
    } on PlatformException catch (error) {
      _logger.log('Secure storage read failed (${error.code}); signed out');
      return null;
    }
    return switch (values) {
      {
        _email: final email,
        _apiToken: final apiToken,
        _accountUuid: final uuid,
        _accountName: final displayName,
      } =>
        Session(
          account: Account(uuid: uuid, displayName: displayName),
          credentials: Credentials(email: email, apiToken: apiToken),
        ),
      _ => null,
    };
  }

  @override
  Future<void> save(Session session) async {
    await _storage.write(key: _email, value: session.credentials.email);
    await _storage.write(key: _apiToken, value: session.credentials.apiToken);
    await _storage.write(key: _accountUuid, value: session.account.uuid);
    await _storage.write(key: _accountName, value: session.account.displayName);
  }

  @override
  Future<void> deleteAllButEmail() async {
    await _storage.delete(key: _apiToken);
    await _storage.delete(key: _accountUuid);
    await _storage.delete(key: _accountName);
  }

  @override
  Future<void> deleteAll() => _storage.deleteAll();

  @override
  Future<String?> rememberedEmail() async {
    try {
      return await _storage.read(key: _email);
    } on PlatformException catch (error) {
      _logger.log(
        'Secure storage read failed (${error.code}); no remembered email',
      );
      return null;
    }
  }
}
