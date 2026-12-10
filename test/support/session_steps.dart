import 'package:bitpocket/core/auth/credentials.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_harness.dart';
import 'fake_bitbucket_adapter.dart';
import 'fixtures.dart';
import 'http_harness.dart';

Finder get emailField => find.byType(TextField).at(0);
Finder get tokenField => find.byType(TextField).at(1);
Finder get signInButton => find.widgetWithText(FilledButton, 'Sign in');

void serveSignedInUser(
  FakeBitbucketAdapter adapter, {
  String scopes = allScopesHeader,
}) => adapter.on(
  'GET',
  'user',
  (_) =>
      FakeResponse.json(fixture('user'), headers: {'x-oauth-scopes': scopes}),
);

Future<void> fillInCredentials(
  WidgetTester tester, [
  Credentials credentials = testCredentials,
]) async {
  await tester.enterText(emailField, credentials.email);
  await tester.enterText(tokenField, credentials.apiToken);
  await tester.pump();
}

Future<void> signIn(
  WidgetTester tester, [
  Credentials credentials = testCredentials,
]) async {
  await fillInCredentials(tester, credentials);
  await tester.ensureVisible(signInButton);
  await tester.tap(signInButton);
  await tester.pumpAndSettle();
}

Future<void> logOut(WidgetTester tester) async {
  await tester.tap(find.text('Log out'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
  await tester.pumpAndSettle();
}
