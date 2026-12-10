import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../support/fake_bitbucket_adapter.dart';
import '../../support/http_harness.dart';

String _slug(Map<String, dynamic> json) => json['slug'] as String;

Map<String, Object?> _page(List<String> slugs, {String? next}) => {
  'values': [
    for (final slug in slugs) {'slug': slug},
  ],
  'next': ?next,
};

void main() {
  late HttpHarness harness;
  late PageIterator pages;

  setUp(() {
    harness = HttpHarness();
    pages = PageIterator(harness.coordinator);
  });

  group('all', () {
    test('returns an empty list when there are no items', () async {
      harness.adapter.onJson('GET', 'repositories/ws', _page([]));

      expect(await pages.all('repositories/ws', _slug), isEmpty);
    });

    test('returns the items of a single page', () async {
      harness.adapter.onJson('GET', 'repositories/ws', _page(['a', 'b']));

      expect(await pages.all('repositories/ws', _slug), ['a', 'b']);
    });

    test('follows next links until the last page', () async {
      harness.adapter
        ..onJson(
          'GET',
          'repositories/ws',
          _page([
            'a',
          ], next: 'https://api.bitbucket.org/2.0/repositories/ws?page=2'),
        )
        ..onJson(
          'GET',
          'repositories/ws?page=2',
          _page([
            'b',
          ], next: 'https://api.bitbucket.org/2.0/repositories/ws?page=3'),
        )
        ..onJson('GET', 'repositories/ws?page=3', _page(['c']));

      expect(await pages.all('repositories/ws', _slug), ['a', 'b', 'c']);
      expect(harness.adapter.requests, hasLength(3));
    });

    test('fails the whole load when any page fails', () async {
      harness.adapter
        ..onJson(
          'GET',
          'repositories/ws',
          _page([
            'a',
          ], next: 'https://api.bitbucket.org/2.0/repositories/ws?page=2'),
        )
        ..on('GET', 'repositories/ws?page=2', (_) => FakeResponse.empty(500));

      await expectLater(
        pages.all('repositories/ws', _slug),
        throwsA(isA<Server>()),
      );
    });

    test('refuses a next link on another host', () async {
      harness.adapter.onJson(
        'GET',
        'repositories/ws',
        _page([
          'a',
        ], next: 'https://evil.example.com/2.0/repositories/ws?page=2'),
      );

      await expectLater(
        pages.all('repositories/ws', _slug),
        throwsA(isA<Server>()),
      );
      expect(harness.adapter.requests, hasLength(1));
    });

    test('fails when a next link repeats', () async {
      const second = 'https://api.bitbucket.org/2.0/repositories/ws?page=2';
      harness.adapter
        ..onJson('GET', 'repositories/ws', _page(['a'], next: second))
        ..onJson('GET', 'repositories/ws?page=2', _page(['b'], next: second));

      await expectLater(
        pages.all('repositories/ws', _slug),
        throwsA(isA<Server>()),
      );
      expect(harness.adapter.requests, hasLength(2));
    });

    test('fails instead of loading more than the maximum of pages', () async {
      pages = PageIterator(harness.coordinator, maxPages: 2);
      harness.adapter
        ..onJson(
          'GET',
          'repositories/ws',
          _page([
            'a',
          ], next: 'https://api.bitbucket.org/2.0/repositories/ws?page=2'),
        )
        ..onJson(
          'GET',
          'repositories/ws?page=2',
          _page([
            'b',
          ], next: 'https://api.bitbucket.org/2.0/repositories/ws?page=3'),
        );

      await expectLater(
        pages.all('repositories/ws', _slug),
        throwsA(isA<Server>()),
      );
      expect(harness.adapter.requests, hasLength(2));
    });

    test('loads exactly the maximum of pages', () async {
      pages = PageIterator(harness.coordinator, maxPages: 2);
      harness.adapter
        ..onJson(
          'GET',
          'repositories/ws',
          _page([
            'a',
          ], next: 'https://api.bitbucket.org/2.0/repositories/ws?page=2'),
        )
        ..onJson('GET', 'repositories/ws?page=2', _page(['b']));

      expect(await pages.all('repositories/ws', _slug), ['a', 'b']);
    });
  });

  group('page', () {
    test('exposes the next link of a page', () async {
      const next = 'https://api.bitbucket.org/2.0/repositories/ws?page=2';
      harness.adapter.onJson(
        'GET',
        'repositories/ws',
        _page(['a'], next: next),
      );

      final page = await pages.page('repositories/ws', _slug);

      expect(page.items, ['a']);
      expect(page.next, Uri.parse(next));
    });

    test('fails with Server when values is missing', () async {
      harness.adapter.onJson('GET', 'repositories/ws', {'size': 0});

      await expectLater(
        pages.page('repositories/ws', _slug),
        throwsA(isA<Server>()),
      );
    });

    test('fails with Server when an item does not parse', () async {
      harness.adapter.onJson('GET', 'repositories/ws', _page(['a']));

      await expectLater(
        pages.page<String>(
          'repositories/ws',
          (json) => throw CheckedFromJsonException(json, 'slug', 'Repo', null),
        ),
        throwsA(isA<Server>()),
      );
    });
  });
}
