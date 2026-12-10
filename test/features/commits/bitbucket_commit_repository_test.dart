import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/features/commits/data/bitbucket_commit_repository.dart';
import 'package:bitpocket/features/commits/data/commit_dtos.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/bitbucket_routes.dart';
import '../../support/http_harness.dart';
import 'commit_payloads.dart';

const _repo = 'acme/api';
const _api = RepositoryRef(workspace: 'acme', slug: 'api');

void main() {
  late HttpHarness harness;
  late BitbucketCommitRepository repository;

  setUp(() {
    harness = HttpHarness();
    repository = BitbucketCommitRepository(
      PageIterator(harness.coordinator),
      harness.coordinator,
    );
  });

  group('a commit', () {
    test('has a title and a short hash', () {
      final commit = Commit(
        hash: '0123456789abcdef',
        message: 'Fix the thing\n\nIt was broken.',
        author: 'Ana',
        date: DateTime.utc(2026, 12),
      );

      expect(commit.title, 'Fix the thing');
      expect(commit.shortHash, '0123456');
    });

    test("is authored by the name in git's author line, never the email", () {
      String authorOf(String raw) => CommitDto(
        hash: '0123456789abcdef',
        date: DateTime.utc(2026, 12),
        author: CommitAuthorDto(raw: raw),
      ).toEntity().author;

      expect(authorOf('Ana Author <ana@example.com>'), 'Ana Author');
      expect(authorOf('<ana@example.com>'), '');
      expect(authorOf('Ana Author'), 'Ana Author');
    });
  });

  test('commits maps each commit; the author is the account name, or the '
      "name in git's author line", () async {
    harness.adapter.onJson('GET', commitsUrl(_repo), {
      'values': [
        commitJson(2, message: 'Second\n\nBody', day: 2),
        commitJson(1, author: 'Bruno Builder', account: false),
      ],
    });

    final page = await repository.commits(_api);

    expect(
      [for (final c in page.commits) (c.title, c.author, c.shortHash)],
      [
        ('Second', 'Ana Author', 'aaaaaaa'),
        ('Fix the thing', 'Bruno Builder', 'aaaaaaa'),
      ],
    );
    expect(page.commits.first.date, DateTime.utc(2026, 12, 2, 10));
    expect(page.next, isNull);
  });

  test('a branch is asked for by name, slash included, and the next part by '
      'the link the page gave', () async {
    const second =
        'https://api.bitbucket.org/2.0/repositories/$_repo/commits'
        '?include=feature%2Fx&page=2';
    harness.adapter
      ..onJson('GET', commitsUrl(_repo, branch: 'feature/x'), {
        'values': [commitJson(2)],
        'next': second,
      })
      ..onJson('GET', second, {
        'values': [commitJson(1)],
      });

    final first = await repository.commits(_api, branch: 'feature/x');
    final rest = await repository.commits(_api, next: first.next);

    expect(first.next, second);
    expect(rest.commits.single.hash, commitHash(1));
    expect(rest.next, isNull);
  });

  test('commit loads one commit by its hash', () async {
    harness.adapter.onJson(
      'GET',
      commitUrl(_repo, commitHash(7)),
      commitJson(7, message: 'Seventh'),
    );

    expect((await repository.commit(_api, commitHash(7))).title, 'Seventh');
  });

  test('a commit without its date is a Server failure', () async {
    harness.adapter.onJson(
      'GET',
      commitUrl(_repo, commitHash(7)),
      commitJson(7)..remove('date'),
    );

    await expectLater(
      repository.commit(_api, commitHash(7)),
      throwsA(isA<Server>()),
    );
  });

  test('branches lists names with their latest commit', () async {
    harness.adapter.onJson('GET', branchesUrl(_repo), {
      'values': [branchJson('main', head: 5), branchJson('feature/x')],
    });

    final branches = await repository.branches(_api);

    expect([for (final b in branches) b.name], ['main', 'feature/x']);
    expect(branches.first.head.hash, commitHash(5));
    expect(branches.first.head.author, 'Ana Author');
  });

  test('a search is sent as a quoted name filter', () async {
    harness.adapter.onJson(
      'GET',
      branchesUrl(_repo, query: r'fix "it" \ now'),
      {'values': <Object>[]},
    );

    await repository.branches(_api, query: r'  fix "it" \ now ');

    expect(
      harness.adapter.requests.single.uri.queryParameters['q'],
      r'name ~ "fix \"it\" \\ now"',
    );
  });
}
