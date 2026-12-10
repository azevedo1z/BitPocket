import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/embedded_fixtures.dart';
import '../login_to_approve_test.dart' as flow;
import 'fixtures.dart';

void main() {
  for (final MapEntry(key: name, value: copy) in embeddedFixtures.entries) {
    test('the embedded copy of $name matches its file', () {
      expect(jsonDecode(copy), fixture(name));
    });
  }

  group('with only the embedded copies, as on a device,', () {
    setUp(() => fixtureSource = (name) => embeddedFixtures[name]!);
    tearDown(() => fixtureSource = defaultFixtureSource);

    flow.main();
  });
}
