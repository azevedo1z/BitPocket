import 'dart:async';

import 'package:bitpocket/core/auth/credential_store.dart';
import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/auth/secure_credential_store.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/core/logging/logging_providers.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/auth/presentation/login_screen.dart';
import 'package:bitpocket/features/inbox/presentation/inbox_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';

/// The real store, counting how often the session is ended after a 401.
final class _CountingCredentialStore implements CredentialStore {
  new(this._store);

  final CredentialStore _store;
  int forgetTokenCalls = 0;

  @override
  Future<void> forgetToken() {
    forgetTokenCalls++;
    return _store.forgetToken();
  }

  @override
  Future<Session?> read() => _store.read();

  @override
  Future<void> save(Session session) => _store.save(session);

  @override
  Future<void> deleteAll() => _store.deleteAll();

  @override
  Future<String?> rememberedEmail() => _store.rememberedEmail();
}

void main() {
  testWidgets('a stored session opens the Inbox without checking the '
      'credentials again', (tester) async {
    final app = await AppHarness.pump(tester, storedSession: testSession);

    expect(find.byType(InboxScreen), findsOneWidget);
    expect(app.adapter.countOf('GET', 'user'), 0);
  });

  testWidgets('a 401 on any call returns to login with a message, keeping '
      'the email and the preferences', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      preferences: {
        'acct.${testAccount.uuid}.pins': <String>['ws/repo'],
      },
    );
    app.adapter.on('GET', 'user/workspaces', (_) => FakeResponse.empty(401));

    unawaited(
      app.container
          .read(requestCoordinatorProvider)
          .getJson('user/workspaces')
          .catchError((_) => <String, Object>{}),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Your session ended. Sign in again.'), findsOneWidget);
    expect(await app.storedSession(), isNull);
    expect(await app.rememberedEmail(), testSession.credentials.email);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller?.text,
      testSession.credentials.email,
    );
    expect(app.preferences.getKeys(), contains(startsWith('acct.')));
  });

  group('a session that ends more than once', () {
    late _CountingCredentialStore store;

    Future<AppHarness> pumpSignedIn(WidgetTester tester) => AppHarness.pump(
      tester,
      storedSession: testSession,
      overrides: [
        credentialStoreProvider.overrideWith(
          (ref) => store = _CountingCredentialStore(
            SecureCredentialStore(
              const FlutterSecureStorage(),
              ref.watch(appLoggerProvider),
            ),
          ),
        ),
      ],
    );

    testWidgets('several 401s at once sign out once', (tester) async {
      final app = await pumpSignedIn(tester);
      final coordinator = app.container.read(requestCoordinatorProvider);
      final held = [app.adapter.hold('GET', 'a'), app.adapter.hold('GET', 'b')];
      for (final path in ['a', 'b']) {
        unawaited(
          coordinator.getJson(path).catchError((_) => <String, Object>{}),
        );
      }
      await tester.pump();

      for (final response in held) {
        response.complete(FakeResponse.empty(401));
      }
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Your session ended. Sign in again.'), findsOneWidget);
      expect(store.forgetTokenCalls, 1);
    });

    // The 401s above reach the session once, because the coordinator that
    // reports them is disposed with the session. This is the session's own
    // guard, for reports that do arrive twice.
    testWidgets('expiring it twice forgets the token once', (tester) async {
      final app = await pumpSignedIn(tester);
      final session = app.container.read(sessionProvider.notifier);

      await tester.runAsync(
        () => Future.wait([session.expire(), session.expire()]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(store.forgetTokenCalls, 1);
    });
  });

  group('credentials are hidden from the log', () {
    // Neither value has a shape the redactor recognises by itself (the
    // email has no dot), so only their registration can hide them.
    const credentials = Credentials(
      email: 'reviewer@intranet',
      apiToken: 'plain-token-not-real',
    );

    String logged(AppHarness app) {
      final logger = app.container.read(appLoggerProvider)
        ..log('sent ${credentials.apiToken} for ${credentials.email}');
      return logger.lines.last;
    }

    testWidgets('after sign-in', (tester) async {
      final app = await AppHarness.pump(tester);
      app.adapter.on(
        'GET',
        'user',
        (_) => FakeResponse.json(
          fixture('user'),
          headers: {'x-oauth-scopes': allScopesHeader},
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), credentials.email);
      await tester.enterText(
        find.byType(TextField).at(1),
        credentials.apiToken,
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.byType(InboxScreen), findsOneWidget);
      expect(logged(app), isNot(contains(credentials.apiToken)));
      expect(logged(app), isNot(contains(credentials.email)));
    });

    testWidgets('after restoring a stored session', (tester) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: const Session(
          account: testAccount,
          credentials: credentials,
        ),
      );

      expect(find.byType(InboxScreen), findsOneWidget);
      expect(logged(app), isNot(contains(credentials.apiToken)));
      expect(logged(app), isNot(contains(credentials.email)));
    });
  });

  testWidgets("logout forgets credentials and the account's preferences", (
    tester,
  ) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      preferences: {
        'acct.${testAccount.uuid}.pins': <String>['ws/repo'],
        'acct.{someone-else}.pins': <String>['ws/other'],
      },
    );
    await app.go(SettingsRoute.path);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(await app.storedSession(), isNull);
    expect(await app.rememberedEmail(), isNull);
    expect(app.preferences.getKeys(), {'acct.{someone-else}.pins'});
  });

  testWidgets('logout cancels requests in flight', (tester) async {
    final app = await AppHarness.pump(tester, storedSession: testSession);
    app.adapter.hold('GET', 'user/workspaces');
    final cancelled = expectLater(
      app.container.read(requestCoordinatorProvider).getJson('user/workspaces'),
      throwsA(isA<RequestCancelledException>()),
    );
    await app.go(SettingsRoute.path);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    await cancelled;
  });

  testWidgets('a target opened while signed out is reached after sign-in', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester);
    await app.go(SettingsRoute.path);
    expect(find.byType(LoginScreen), findsOneWidget);
    app.adapter.on(
      'GET',
      'user',
      (_) => FakeResponse.json(
        fixture('user'),
        headers: {'x-oauth-scopes': allScopesHeader},
      ),
    );

    await tester.enterText(find.byType(TextField).at(0), 'r@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'token');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(app.location, SettingsRoute.path);
  });
}
