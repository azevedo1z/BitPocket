import 'dart:convert';
import 'dart:io';

String Function(String name) fixtureSource = defaultFixtureSource;

String defaultFixtureSource(String name) =>
    File('test/fixtures/$name.json').readAsStringSync();

Map<String, dynamic> fixture(String name) =>
    jsonDecode(fixtureSource(name)) as Map<String, dynamic>;

Map<String, dynamic> captured(String name) =>
    jsonDecode(File('test/fixtures/captured/$name.json').readAsStringSync())
        as Map<String, dynamic>;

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
