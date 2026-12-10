import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/fixtures.dart';
import '../test/support/login_to_approve_flow.dart';
import 'embedded_fixtures.dart';

/// Run on an emulator or device: `flutter test integration_test`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // The device has no `test/fixtures/` folder.
  fixtureSource = (name) => embeddedFixtures[name]!;

  testWidgets(
    'sign in, open a pull request from the Inbox and approve it',
    loginToApprove,
  );
}
