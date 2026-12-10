import 'dart:convert';
import 'dart:io';

/// Where [fixture] reads a payload's JSON text from: `test/fixtures/` on
/// the host. The integration test, which runs on a device without those
/// files, replaces it with its embedded copies before pumping the app.
String Function(String name) fixtureSource = defaultFixtureSource;

String defaultFixtureSource(String name) =>
    File('test/fixtures/$name.json').readAsStringSync();

/// Loads a hand-written API payload: the story the tests tell. Its shape is
/// checked against the captured responses (`captured_responses_test.dart`).
Map<String, dynamic> fixture(String name) =>
    jsonDecode(fixtureSource(name)) as Map<String, dynamic>;

/// Loads a response captured from the real API and scrubbed (structure,
/// enums, numbers and dates kept; every other string replaced), from
/// `test/fixtures/captured/`. The lists are trimmed and carry no `next`.
Map<String, dynamic> captured(String name) =>
    jsonDecode(File('test/fixtures/captured/$name.json').readAsStringSync())
        as Map<String, dynamic>;

/// Every key path in [json], written like a `fields` selector (lists are
/// looked through): `values.author.uuid`.
Set<String> keyPathsOf(Object? json, [String prefix = '']) => switch (json) {
  final List<dynamic> items => {
    for (final item in items) ...keyPathsOf(item, prefix),
  },
  final Map<String, dynamic> object => {
    for (final MapEntry(:key, :value) in object.entries) ...{
      '$prefix$key',
      ...keyPathsOf(value, '$prefix$key.'),
    },
  },
  _ => const {},
};
