import 'package:bitpocket/features/auth/presentation/login_screen.dart';
import 'package:bitpocket/features/settings/presentation/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/http_harness.dart';
import '../../support/sample_account.dart';
import '../../support/session_steps.dart';

Future<AppHarness> _openSettings(
  WidgetTester tester, {
  void Function(FakeBitbucketAdapter adapter) serve = serveSampleAccount,
}) async {
  final app = await AppHarness.pump(
    tester,
    storedSession: testSession,
    serve: serve,
  );
  await tester.tap(find.text('Settings').last);
  await tester.pumpAndSettle();
  return app;
}

void main() {
  testWidgets('shows the account and the app version', (tester) async {
    await _openSettings(tester);

    expect(find.text(testAccount.displayName), findsOneWidget);
    expect(find.text(testCredentials.email), findsOneWidget);
    expect(find.text('1.2.0 (7)'), findsOneWidget);
  });

  group('the theme', () {
    Brightness brightness(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(SettingsScreen))).brightness;

    Future<void> choose(WidgetTester tester, String option) async {
      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }

    testWidgets('is light until one is chosen', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await _openSettings(tester);

      expect(find.text('Light'), findsOneWidget);
      expect(brightness(tester), Brightness.light);
    });

    testWidgets('choosing dark applies it at once and remembers it', (
      tester,
    ) async {
      final app = await _openSettings(tester);

      await choose(tester, 'Dark');

      expect(brightness(tester), Brightness.dark);
      expect(find.text('Dark'), findsOneWidget);
      expect(app.preferences.getString('app.theme'), 'dark');
    });

    testWidgets('dismissing the choice keeps the current one', (tester) async {
      final app = await _openSettings(tester);

      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      expect(brightness(tester), Brightness.light);
      expect(app.preferences.getString('app.theme'), isNull);
    });

    testWidgets('the choice survives logging out', (tester) async {
      final app = await _openSettings(tester);
      await choose(tester, 'Dark');

      await logOut(tester);

      expect(app.preferences.getString('app.theme'), 'dark');
      expect(
        Theme.of(tester.element(find.byType(LoginScreen))).brightness,
        Brightness.dark,
      );
    });
  });

  group('the profile picture', () {
    Future<void> openWithPicture(WidgetTester tester, FakeResponse answer) =>
        _openSettings(
          tester,
          serve: (adapter) {
            serveSampleAccount(adapter);
            adapter.on('GET', accountAvatarUrl, (_) => answer);
          },
        );

    FakeResponse pictureAt(String address) => FakeResponse.json({
      'links': {
        'avatar': {'href': address},
      },
    });

    Finder picture() => find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Image),
    );

    testWidgets('is the one Bitbucket has for the account', (tester) async {
      await openWithPicture(
        tester,
        pictureAt('https://avatars.example.com/me.png'),
      );

      expect(picture(), findsOneWidget);
    });

    for (final (reason, answer) in [
      (
        'its address is not https',
        pictureAt('http://avatars.example.com/me.png'),
      ),
      ('Bitbucket fails to say where it is', FakeResponse.empty(503)),
    ]) {
      testWidgets('is the initials when $reason', (tester) async {
        await openWithPicture(tester, answer);

        expect(picture(), findsNothing);
        expect(find.text('TR'), findsOneWidget);
      });
    }
  });

  testWidgets('exports the log as a text file that names requests and holds '
      'no token and no email', (tester) async {
    final app = await _openSettings(tester);

    await tester.tap(find.text('Export logs'));
    await tester.pumpAndSettle();

    final (:fileName, :text) = app.shares.shared.single;
    expect(fileName, 'bitpocket-log.txt');
    expect(text, contains('GET /2.0/user/workspaces -> 200'));
    expect(text, isNot(contains(testCredentials.apiToken)));
    expect(text, isNot(contains(testCredentials.email)));
    expect(text, isNot(contains('Basic ')));
  });

  testWidgets('says when the log could not be exported', (tester) async {
    final app = await _openSettings(tester);
    app.shares.failure = Exception('no app can receive the file');

    await tester.tap(find.text('Export logs'));
    await tester.pumpAndSettle();

    expect(find.text('Could not export the logs.'), findsOneWidget);
    expect(app.shares.shared, isEmpty);
  });

  testWidgets('opens the open-source licenses under the app name and version', (
    tester,
  ) async {
    await _openSettings(tester);

    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.text('BitPocket'), findsOneWidget);
    expect(find.text('1.2.0 (7)'), findsOneWidget);
  });

  testWidgets('logging out returns to the login screen', (tester) async {
    await _openSettings(tester);

    await logOut(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('cancelling the log out keeps the session', (tester) async {
    final app = await _openSettings(tester);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(await app.storedSession(), isNotNull);
  });
}
