import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/auth/secure_credential_store.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _FailingStorage extends Mock implements FlutterSecureStorage;

const _session = Session(
  account: Account(uuid: '{u1}', displayName: 'Test Reviewer'),
  credentials: Credentials(email: 'reviewer@example.com', apiToken: 'tok'),
);

void main() {
  late SecureCredentialStore store;
  late AppLogger logger;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    logger = AppLogger();
    store = SecureCredentialStore(const FlutterSecureStorage(), logger);
  });

  test('reads back the saved session', () async {
    await store.save(_session);

    final read = await store.read();

    expect(read?.account, _session.account);
    expect(read?.credentials.email, 'reviewer@example.com');
    expect(read?.credentials.apiToken, 'tok');
  });

  test('reads nothing when nothing was saved', () async {
    expect(await store.read(), isNull);
  });

  test('deleteAllButEmail signs out but remembers the email', () async {
    await store.save(_session);

    await store.deleteAllButEmail();

    expect(await store.read(), isNull);
    expect(await store.rememberedEmail(), 'reviewer@example.com');
  });

  test('deleteAll forgets everything', () async {
    await store.save(_session);

    await store.deleteAll();

    expect(await store.read(), isNull);
    expect(await store.rememberedEmail(), isNull);
  });

  test('a storage read failure counts as signed out and is logged without '
      'values', () async {
    final failing = _FailingStorage();
    when(failing.readAll).thenThrow(PlatformException(code: 'keystore'));
    store = SecureCredentialStore(failing, logger);

    expect(await store.read(), isNull);
    expect(logger.lines.single, contains('Secure storage read failed'));
  });

  test('a failure to read the remembered email yields none and is logged '
      'without values', () async {
    final failing = _FailingStorage();
    when(() => failing.read(key: any(named: 'key'))).thenThrow(
      PlatformException(
        code: 'keystore',
        message: 'Could not decrypt reviewer@example.com',
      ),
    );
    store = SecureCredentialStore(failing, logger);

    expect(await store.rememberedEmail(), isNull);
    expect(logger.lines.single, contains('keystore'));
    expect(logger.lines.single, isNot(contains('reviewer@example.com')));
  });

  test('a storage read failure logs the error code, not what the platform '
      'reports with it', () async {
    final failing = _FailingStorage();
    when(failing.readAll).thenThrow(
      PlatformException(
        code: 'keystore',
        message: 'Could not decrypt the entry stored-token-not-real',
        details: {'apiToken': 'stored-token-not-real'},
      ),
    );
    store = SecureCredentialStore(failing, logger);

    await store.read();

    expect(logger.lines.single, contains('keystore'));
    expect(logger.lines.single, isNot(contains('stored-token-not-real')));
  });
}
