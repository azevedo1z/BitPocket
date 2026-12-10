import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/inbox/domain/inbox.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_test/flutter_test.dart';

RepositoryRef _repo(int n, {String workspace = 'acme'}) =>
    RepositoryRef(workspace: workspace, slug: 'repo-$n');

PullRequestSummary _pr(DateTime updatedOn) => PullRequestSummary(
  repository: _repo(1),
  id: 1,
  title: 't',
  author: const UserRef(uuid: '{a}', displayName: 'A'),
  updatedOn: updatedOn,
);

void main() {
  group('inboxSources', () {
    test('Reviewing queries every repository up to the cap', () {
      final repositories = [for (var n = 0; n < 50; n++) _repo(n)];

      final plan = inboxSources(
        InboxFilter.reviewing,
        repositories: repositories,
        pinned: const {},
      );

      expect(plan.sources, hasLength(50));
      expect(plan.pinnedOnly, isFalse);
    });

    test('above the cap, Reviewing queries pinned repositories only', () {
      final repositories = [for (var n = 0; n < 51; n++) _repo(n)];

      final plan = inboxSources(
        InboxFilter.reviewing,
        repositories: repositories,
        pinned: {_repo(3), _repo(7), _repo(999)},
      );

      expect(plan.sources, [ReviewingIn(_repo(3)), ReviewingIn(_repo(7))]);
      expect(plan.pinnedOnly, isTrue);
    });

    test('Mine queries each workspace once', () {
      final plan = inboxSources(
        InboxFilter.mine,
        repositories: [
          _repo(1),
          _repo(2),
          _repo(3, workspace: 'globex'),
        ],
        pinned: const {},
      );

      expect(plan.sources, const [AuthoredIn('acme'), AuthoredIn('globex')]);
    });
  });

  group('new since the last visit', () {
    final lastSeen = DateTime.utc(2026, 12, 5, 12);

    test('only items updated after the last visit are new', () {
      final items = [
        _pr(lastSeen.add(const Duration(minutes: 1))),
        _pr(lastSeen),
        _pr(lastSeen.subtract(const Duration(days: 1))),
      ];

      expect(countNew(items, lastSeen), 1);
    });

    test('nothing is new before the first visit was recorded', () {
      expect(countNew([_pr(lastSeen)], null), 0);
    });

    test('latestUpdate is the newest updatedOn, null for no items', () {
      final newest = lastSeen.add(const Duration(hours: 1));

      expect(latestUpdate([_pr(lastSeen), _pr(newest)]), newest);
      expect(latestUpdate(const []), isNull);
    });
  });

  test('reviewStateOf finds the user among participants', () {
    final pr = _pr(DateTime.utc(2026)).copyWith(
      participants: const [
        Participant(
          user: UserRef(uuid: '{me}', displayName: 'Me'),
          state: ReviewState.changesRequested,
        ),
        Participant(
          user: UserRef(uuid: '{other}', displayName: 'Other'),
          state: ReviewState.approved,
        ),
      ],
    );

    expect(pr.participants.reviewStateOf('{me}'), ReviewState.changesRequested);
    expect(pr.participants.reviewStateOf('{nobody}'), ReviewState.none);
  });

  group('BuildStatus.combine', () {
    test('any failure wins', () {
      expect(
        BuildStatus.combine([
          BuildStatus.successful,
          BuildStatus.failed,
          BuildStatus.inProgress,
        ]),
        BuildStatus.failed,
      );
    });

    test('running beats stopped and success', () {
      expect(
        BuildStatus.combine([BuildStatus.stopped, BuildStatus.inProgress]),
        BuildStatus.inProgress,
      );
      expect(
        BuildStatus.combine([BuildStatus.successful, BuildStatus.inProgress]),
        BuildStatus.inProgress,
      );
      expect(
        BuildStatus.combine([BuildStatus.successful, BuildStatus.stopped]),
        BuildStatus.stopped,
      );
    });

    test('success needs every build successful; none without builds', () {
      expect(
        BuildStatus.combine([BuildStatus.successful, BuildStatus.successful]),
        BuildStatus.successful,
      );
      expect(BuildStatus.combine(const []), BuildStatus.none);
    });
  });
}
