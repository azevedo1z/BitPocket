import 'package:bitpocket/core/routing/session_redirect.dart';
import 'package:flutter_test/flutter_test.dart';

String? _redirect(bool? signedIn, String location) =>
    sessionRedirect(signedIn: signedIn, location: Uri.parse(location));

void main() {
  test(
    'while the session is unknown, waits on the splash keeping the target',
    () {
      expect(_redirect(null, '/inbox'), '/splash?from=%2Finbox');
      expect(_redirect(null, '/splash?from=%2Finbox'), isNull);
    },
  );

  test('signed out goes to login keeping the target', () {
    expect(_redirect(false, '/settings'), '/login?from=%2Fsettings');
    expect(
      _redirect(false, '/splash?from=%2Fsettings'),
      '/login?from=%2Fsettings',
    );
    expect(_redirect(false, '/login'), isNull);
  });

  test('signed in leaves the gates for the target or the Inbox', () {
    expect(_redirect(true, '/login?from=%2Fsettings'), '/settings');
    expect(_redirect(true, '/splash'), '/inbox');
    expect(_redirect(true, '/settings'), isNull);
  });

  test('a from parameter that is not an app path is ignored', () {
    expect(_redirect(true, '/login?from=https%3A%2F%2Fevil.example'), '/inbox');
    expect(_redirect(true, '/login?from=%2F%2Fevil.example'), '/inbox');
  });
}
