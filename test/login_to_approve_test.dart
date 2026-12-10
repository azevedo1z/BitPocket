import 'package:flutter_test/flutter_test.dart';

import 'support/login_to_approve_flow.dart';

void main() {
  testWidgets(
    'sign in, open a pull request from the Inbox and approve it',
    loginToApprove,
  );
}
