import 'dart:async';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/inbox/domain/inbox.dart';
import 'package:bitpocket/features/inbox/domain/load_inbox.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_test/flutter_test.dart';

const _me = '{me}';
const _web = RepositoryRef(workspace: 'acme', slug: 'web');
const _api = RepositoryRef(workspace: 'acme', slug: 'api');

PullRequestSummary _pr(RepositoryRef repository, int id, {int day = 1}) =>
    PullRequestSummary(
      repository: repository,
      id: id,
      title: '${repository.slug} #$id',
      author: const UserRef(uuid: '{a}', displayName: 'A'),
      updatedOn: DateTime.utc(2026, 12, day),
    );

final class _ScriptedPullRequests implements PullRequestRepository {
  final Map<String, Completer<List<PullRequestSummary>>> calls = {};

  Completer<List<PullRequestSummary>> _call(String key) =>
      calls.putIfAbsent(key, Completer.new);

  @override
  Future<List<PullRequestSummary>> reviewing(
    RepositoryRef repository, {
    required String userUuid,
  }) => _call('reviewing ${repository.fullName} $userUuid').future;

  @override
  Future<List<PullRequestSummary>> authoredBy(
    String workspace, {
    required String userUuid,
  }) => _call('authored $workspace $userUuid').future;

  @override
  Future<List<PullRequestSummary>> openPullRequests(RepositoryRef r) =>
      throw UnimplementedError();

  @override
  Future<BuildStatus> buildStatus(PullRequestKey pullRequest) =>
      throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late _ScriptedPullRequests pullRequests;
  late LoadInbox loadInbox;

  setUp(() {
    pullRequests = _ScriptedPullRequests();
    loadInbox = LoadInbox(pullRequests);
  });

  test('starts every query at once and shows results as they arrive', () async {
    final snapshots = <InboxSnapshot>[];
    final done = loadInbox(
      const [ReviewingIn(_web), ReviewingIn(_api)],
      userUuid: _me,
      pinnedOnly: false,
    ).forEach(snapshots.add);
    await pumpEventQueue();
    expect(pullRequests.calls.keys, [
      'reviewing acme/web {me}',
      'reviewing acme/api {me}',
    ]);
    expect(snapshots.single.pending, hasLength(2));

    pullRequests.calls['reviewing acme/web {me}']!.complete([_pr(_web, 1)]);
    await pumpEventQueue();
    expect(snapshots.last.items, [_pr(_web, 1)]);
    expect(snapshots.last.pending, {const ReviewingIn(_api)});

    pullRequests.calls['reviewing acme/api {me}']!.complete([
      _pr(_api, 7, day: 3),
    ]);
    await done;
    expect(snapshots.last.items, [_pr(_api, 7, day: 3), _pr(_web, 1)]);
    expect(snapshots.last.isComplete, isTrue);
  });

  test('a failing source is listed without hiding the others', () async {
    final result = loadInbox(
      const [ReviewingIn(_web), ReviewingIn(_api)],
      userUuid: _me,
      pinnedOnly: false,
    ).last;
    await pumpEventQueue();

    pullRequests.calls['reviewing acme/web {me}']!.complete([_pr(_web, 1)]);
    final retryAt = DateTime.utc(2026, 12, 5, 13);
    pullRequests.calls['reviewing acme/api {me}']!.completeError(
      RateLimited(retryAt),
    );
    final snapshot = await result;

    expect(snapshot.items, [_pr(_web, 1)]);
    expect(snapshot.failures.keys, const [ReviewingIn(_api)]);
    expect(snapshot.failures.values.single, isA<RateLimited>());
  });

  test(
    'a retry keeps loaded items and replaces only the retried failures',
    () async {
      final previous = InboxSnapshot(
        items: [_pr(_web, 1)],
        pending: const {},
        failures: {const ReviewingIn(_api): const Network()},
        pinnedOnly: false,
      );

      final result = loadInbox(
        const [ReviewingIn(_api)],
        userUuid: _me,
        pinnedOnly: false,
        previous: previous,
      ).last;
      await pumpEventQueue();
      pullRequests.calls['reviewing acme/api {me}']!.complete([_pr(_api, 2)]);
      final snapshot = await result;

      expect(snapshot.items, hasLength(2));
      expect(snapshot.failures, isEmpty);
    },
  );

  test('the same pull request from two sources appears once', () async {
    final result = loadInbox(
      const [AuthoredIn('acme'), ReviewingIn(_web)],
      userUuid: _me,
      pinnedOnly: false,
    ).last;
    await pumpEventQueue();

    pullRequests.calls['authored acme {me}']!.complete([_pr(_web, 1)]);
    pullRequests.calls['reviewing acme/web {me}']!.complete([_pr(_web, 1)]);

    expect((await result).items, hasLength(1));
  });

  test('an error that is not an API failure ends the load as that error, '
      'not as a failing source', () async {
    final snapshots = loadInbox(
      const [ReviewingIn(_web), ReviewingIn(_api)],
      userUuid: _me,
      pinnedOnly: false,
    );
    final outcome = expectLater(
      snapshots,
      emitsInOrder([anything, emitsError(isStateError), emitsDone]),
    );
    await pumpEventQueue();

    pullRequests.calls['reviewing acme/web {me}']!.completeError(
      StateError('a programming error'),
    );

    await outcome;
  });

  test('no sources gives one empty, complete snapshot', () async {
    final snapshots = await loadInbox(
      const [],
      userUuid: _me,
      pinnedOnly: true,
    ).toList();

    expect(snapshots.single.items, isEmpty);
    expect(snapshots.single.isComplete, isTrue);
    expect(snapshots.single.pinnedOnly, isTrue);
  });
}
