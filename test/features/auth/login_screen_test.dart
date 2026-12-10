import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/auth/presentation/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';

Finder get _emailField => find.byType(TextField).at(0);
Finder get _tokenField => find.byType(TextField).at(1);
Finder get _signInButton => find.widgetWithText(FilledButton, 'Sign in');

Future<void> _fillIn(WidgetTester tester) async {
  await tester.enterText(_emailField, 'reviewer@example.com');
  await tester.enterText(_tokenField, 'test-token-not-real');
  await tester.pump();
}

Future<void> _signIn(WidgetTester tester) async {
  await _fillIn(tester);
  await tester.tap(_signInButton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens on the login screen when signed out', (tester) async {
    final app = await AppHarness.pump(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(app.location, startsWith(LoginRoute.path));
  });

  testWidgets('sign in stays disabled until email and token are filled', (
    tester,
  ) async {
    await AppHarness.pump(tester);
    FilledButton button() => tester.widget<FilledButton>(_signInButton);

    expect(button().onPressed, isNull);
    await tester.enterText(_emailField, 'reviewer@example.com');
    await tester.pump();
    expect(button().onPressed, isNull);
    await tester.enterText(_tokenField, '   ');
    await tester.pump();
    expect(button().onPressed, isNull);
    await tester.enterText(_tokenField, 'token');
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('lists every required scope with the feature it serves', (
    tester,
  ) async {
    await AppHarness.pump(tester);

    for (final (scope, feature) in [
      ('read:user:bitbucket', 'Sign in and show your name'),
      ('read:workspace:bitbucket', 'List your workspaces'),
      (
        'read:repository:bitbucket',
        'Repositories, branches, commits and merge options',
      ),
      (
        'read:pullrequest:bitbucket',
        'Inbox, pull requests, diffs and comments',
      ),
      (
        'write:pullrequest:bitbucket',
        'Approve, request changes, decline, merge and comment',
      ),
      ('read:pipeline:bitbucket', 'Pipelines runs and logs'),
    ]) {
      final row = find.widgetWithText(ListTile, scope);
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text(feature)),
        findsOneWidget,
      );
    }
    expect(find.byType(ListTile), findsNWidgets(6));
  });

  testWidgets("the token link opens Atlassian's API token page", (
    tester,
  ) async {
    final app = await AppHarness.pump(tester);

    await tester.tap(find.text('Create an API token'));

    expect(app.links.opened, [apiTokenPage]);
  });

  testWidgets('a valid token signs in with one request and opens the Inbox', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester);
    app.adapter.on(
      'GET',
      'user',
      (_) => FakeResponse.json(
        fixture('user'),
        headers: {'x-oauth-scopes': allScopesHeader},
      ),
    );

    await _signIn(tester);

    expect(app.location, InboxRoute.path);
    expect(app.adapter.countOf('GET', 'user'), 1);
    final stored = await app.storedSession();
    expect(stored?.account, testAccount);
  });

  testWidgets('a wrong token says so and stores nothing', (tester) async {
    final app = await AppHarness.pump(tester);
    app.adapter.on('GET', 'user', (_) => FakeResponse.empty(401));

    await _signIn(tester);

    expect(find.text('Wrong email or API token.'), findsOneWidget);
    expect(await app.storedSession(), isNull);
  });

  testWidgets('a token without every scope names the missing ones', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester);
    app.adapter.on(
      'GET',
      'user',
      (_) => FakeResponse.json(
        fixture('user'),
        headers: {
          'x-oauth-scopes': allScopesHeader.replaceAll(
            ', read:pipeline:bitbucket',
            '',
          ),
        },
      ),
    );

    await _signIn(tester);

    expect(
      find.text('The token is missing these scopes: read:pipeline:bitbucket'),
      findsOneWidget,
    );
    expect(await app.storedSession(), isNull);
  });

  testWidgets('a token refused for a missing scope names the scope Bitbucket '
      'asks for', (tester) async {
    final app = await AppHarness.pump(tester);
    app.adapter.on(
      'GET',
      'user',
      // Synthetic: the 403 shape the request coordinator reads.
      (_) => FakeResponse.json({
        'type': 'error',
        'error': {
          'message': 'Your credentials lack one or more required scopes.',
          'detail': {
            'granted': ['read:repository:bitbucket'],
            'required': ['read:user:bitbucket'],
          },
        },
      }, status: 403),
    );

    await _signIn(tester);

    expect(
      find.text('The token is missing these scopes: read:user:bitbucket'),
      findsOneWidget,
    );
    expect(await app.storedSession(), isNull);
  });

  testWidgets('no connection shows the network message', (tester) async {
    final app = await AppHarness.pump(tester);
    app.adapter.on(
      'GET',
      'user',
      (request) => throw FakeBitbucketAdapter.networkError(request),
    );

    await _signIn(tester);

    expect(
      find.text('No connection to Bitbucket. Check your network.'),
      findsOneWidget,
    );
  });

  testWidgets('the button is disabled while signing in (no double submit)', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester);
    final response = app.adapter.hold('GET', 'user');
    await _fillIn(tester);

    await tester.tap(_signInButton);
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    response.complete(FakeResponse.empty(401));
    await tester.pumpAndSettle();
    expect(app.adapter.requests, hasLength(1));
  });

  testWidgets('shows the screen in Brazilian Portuguese', (tester) async {
    await AppHarness.pump(tester, locale: const Locale('pt', 'BR'));

    expect(find.text('Entrar no Bitbucket'), findsOneWidget);
    expect(find.text('Execuções e logs do Pipelines'), findsOneWidget);
  });
}
