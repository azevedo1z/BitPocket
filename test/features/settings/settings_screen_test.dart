import 'package:bitpocket/features/auth/presentation/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/http_harness.dart';
import '../../support/sample_account.dart';

Future<AppHarness> _openSettings(WidgetTester tester) async {
  final app = await AppHarness.pump(
    tester,
    storedSession: testSession,
    serve: serveSampleAccount,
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

  testWidgets('opens the open-source licenses', (tester) async {
    await _openSettings(tester);

    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.text('BitPocket'), findsWidgets);
  });

  testWidgets('logging out returns to the login screen', (tester) async {
    await _openSettings(tester);

    await tester.tap(find.text('Log out'));

    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
