import 'package:bitpocket/core/storage/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test("clearAccount removes only that account's preferences", () async {
    SharedPreferences.setMockInitialValues({
      'acct.{u1}.pins': <String>['ws/a'],
      'acct.{u1}.lastSeen': '2026-12-05T12:00:00Z',
      'acct.{u2}.pins': <String>['ws/b'],
      'app.theme': 'system',
    });
    final preferences = await SharedPreferences.getInstance();

    await PreferencesStore(preferences).clearAccount('{u1}');

    expect(preferences.getKeys(), {'acct.{u2}.pins', 'app.theme'});
  });
}
