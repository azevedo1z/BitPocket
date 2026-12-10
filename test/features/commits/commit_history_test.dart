import 'dart:async';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/commits/application/commits_providers.dart';
import 'package:bitpocket/features/commits/data/commits_data_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:bitpocket/features/commits/domain/commit_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _api = RepositoryRef(workspace: 'acme', slug: 'api');

Commit _commit(String hash) => Commit(
  hash: hash,
  message: 'Commit $hash',
  author: 'Ana Author',
  date: DateTime.utc(2026, 12),
);

final class _ScriptedCommits implements CommitRepository {
  new(this.firstPage);

  CommitPage firstPage;
  final Completer<CommitPage> nextPage = Completer();

  @override
  Future<CommitPage> commits(
    RepositoryRef repository, {
    String? branch,
    String? next,
  }) => next == null ? Future.syncValue(firstPage) : nextPage.future;

  @override
  Future<Commit> commit(RepositoryRef repository, String hash) =>
      throw UnimplementedError();

  @override
  Future<List<Branch>> branches(
    RepositoryRef repository, {
    String query = '',
  }) => throw UnimplementedError();
}

void main() {
  test('a next part that arrives after a refresh does not replace the '
      'refreshed history', () async {
    final commits = _ScriptedCommits(
      CommitPage([_commit('old')], next: 'page-2'),
    );
    final container = ProviderContainer.test(
      overrides: [commitRepositoryProvider.overrideWithValue(commits)],
    );
    final history = commitHistoryProvider((_api, null));
    container.listen(history, (_, _) {});
    await container.read(history.future);

    final loadingMore = container.read(history.notifier).loadMore();
    commits.firstPage = CommitPage([_commit('fresh')]);
    await container.refresh(history.future);
    commits.nextPage.complete(CommitPage([_commit('older')]));
    await loadingMore;

    final shown = container.read(history).requireValue;
    expect([for (final commit in shown.commits) commit.hash], ['fresh']);
    expect(shown.hasMore, isFalse);
  });
}
