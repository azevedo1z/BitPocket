import 'dart:async';

import 'package:bitpocket/core/auth/credential_store.dart';
import 'package:bitpocket/core/auth/secure_credential_store.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/logging/logging_providers.dart';
import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final credentialStoreProvider = Provider<CredentialStore>(
  (ref) => SecureCredentialStore(
    const FlutterSecureStorage(),
    ref.watch(appLoggerProvider),
  ),
);

final sessionProvider = AsyncNotifierProvider<SessionNotifier, Session?>(
  SessionNotifier.new,
);

final sessionExpiredProvider = NotifierProvider<SessionExpiredNotice, bool>(
  SessionExpiredNotice.new,
);

class SessionNotifier extends AsyncNotifier<Session?> {
  CredentialStore get _store => ref.read(credentialStoreProvider);

  @override
  Future<Session?> build() async {
    final session = await _store.read();
    if (session != null) _hideFromLogs(session);
    return session;
  }

  Future<void> signIn(Session session) async {
    _hideFromLogs(session);
    await _store.save(session);
    ref.read(sessionExpiredProvider.notifier).dismiss();
    state = AsyncData(session);
  }

  Future<void> signOut() async {
    final current = state.value;
    if (current == null) return;
    state = const AsyncData(null);
    await _forget(_store.deleteAll);
    await ref.read(preferencesStoreProvider).clearAccount(current.account.uuid);
  }

  Future<void> expire() async {
    if (state.value == null) return;
    state = const AsyncData(null);
    ref.read(sessionExpiredProvider.notifier).show();
    await _forget(_store.deleteAllButEmail);
  }

  Future<void> _forget(Future<void> Function() delete) async {
    try {
      await delete();
    } on PlatformException catch (error) {
      ref
          .read(appLoggerProvider)
          .log('Secure storage delete failed (${error.code})');
    }
  }

  void _hideFromLogs(Session session) {
    ref.read(appLoggerProvider).redactor
      ..addSecret(session.credentials.apiToken)
      ..addSecret(session.credentials.email);
  }
}

class SessionExpiredNotice extends Notifier<bool> {
  @override
  bool build() => false;

  void show() => state = true;

  void dismiss() => state = false;
}
