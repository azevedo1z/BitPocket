import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/features/pull_requests/data/bitbucket_pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/bitbucket_routes.dart';
import '../../support/fixtures.dart';
import '../../support/http_harness.dart';
import '../../support/json_paths.dart';

const _repo = 'acme/web-app';
const _webApp = RepositoryRef(workspace: 'acme', slug: 'web-app');
const PullRequestKey _pullRequest = (_webApp, 42);
const _diff = DiffSource.pullRequest(_pullRequest);
const _me = '{11111111-1111-4111-8111-111111111111}';

const _ana = UserRef(
  uuid: '{bbbbbbbb-0000-4000-8000-000000000001}',
  displayName: 'Ana Author',
);

Map<String, Object> _commentLinkedTo(String codeHref) => {
  'values': [
    {
      'id': 1,
      'user': {'display_name': 'Ana Author'},
      'created_on': '2026-12-04T14:10:00.000000+00:00',
      'content': {'raw': 'Here.'},
      'links': {
        'code': {'href': codeHref},
      },
    },
  ],
};

(Type, String, DateTime) _summaryOf(ActivityEntry entry) =>
    (entry.runtimeType, entry.actor, entry.date);

(FileChange, String?, String?, int, int) _fileSummaryOf(DiffFile file) => (
  file.change,
  file.oldPath,
  file.newPath,
  file.linesAdded,
  file.linesRemoved,
);

void main() {
  late HttpHarness harness;
  late BitbucketPullRequestRepository repository;

  setUp(() {
    harness = HttpHarness();
    repository = BitbucketPullRequestRepository(
      PageIterator(harness.coordinator),
      harness.coordinator,
    );
  });

  test('openPullRequests parses the open pull requests', () async {
    harness.adapter.onJson(
      'GET',
      openPullRequestsUrl(_repo),
      fixture('pullrequests_open'),
    );

    final pullRequests = await repository.openPullRequests(_webApp);

    expect(
      pullRequests.first,
      PullRequestSummary(
        repository: _webApp,
        id: 42,
        title: 'Add retry button to the error view',
        author: _ana,
        updatedOn: DateTime.utc(2026, 12, 4, 15, 30),
      ),
    );
    expect(pullRequests, hasLength(2));
  });

  group('reviewing', () {
    test(
      "maps each pull request with its participants' review states",
      () async {
        harness.adapter.onJson(
          'GET',
          reviewingUrl(_repo, _me),
          fixture('pullrequests_reviewing'),
        );

        final pullRequests = await repository.reviewing(_webApp, userUuid: _me);

        expect(
          [
            for (final pr in pullRequests)
              (pr.id, pr.participants.reviewStateOf(_me)),
          ],
          [(42, ReviewState.approved), (40, ReviewState.changesRequested)],
        );
        expect(
          pullRequests.first.participants.reviewStateOf(_ana.uuid),
          ReviewState.none,
        );
      },
    );

    for (final optional in [
      'values.participants',
      'values.participants.state',
    ]) {
      test('still lists the pull requests without "$optional"', () async {
        harness.adapter.onJson(
          'GET',
          reviewingUrl(_repo, _me),
          withoutKey(fixture('pullrequests_reviewing'), optional),
        );

        final pullRequests = await repository.reviewing(_webApp, userUuid: _me);

        expect([for (final pr in pullRequests) pr.id], [42, 40]);
      });
    }
  });

  group('detail', () {
    test('maps the pull request', () async {
      harness.adapter.onJson(
        'GET',
        pullRequestUrl(_repo, 42),
        fixture('pullrequest_detail'),
      );

      final detail = await repository.detail(_pullRequest);

      expect(
        detail,
        PullRequestDetail(
          repository: _webApp,
          id: 42,
          title: 'APP-12 Add retry button to the error view',
          description: 'Shows a retry button. Follow-up in OPS-3.',
          state: PullRequestState.open,
          author: _ana,
          sourceBranch: 'feature/APP-12-retry',
          destinationBranch: 'main',
          sourceCommit: 'aaaaaaaaaaaa1111111111111111111111111111',
          reviewers: const [
            Participant(
              user: UserRef(uuid: _me, displayName: 'Test Reviewer'),
              state: ReviewState.none,
            ),
            Participant(
              user: UserRef(
                uuid: '{bbbbbbbb-0000-4000-8000-000000000002}',
                displayName: 'Bruno Builder',
              ),
              state: ReviewState.approved,
            ),
          ],
          jiraIssues: [
            JiraIssue(
              'APP-12',
              Uri.parse('https://example.atlassian.net/browse/APP-12'),
            ),
            JiraIssue(
              'OPS-3',
              Uri.parse('https://example.atlassian.net/browse/OPS-3'),
            ),
          ],
        ),
      );
    });

    for (final (apiState, state) in [
      ('OPEN', PullRequestState.open),
      ('MERGED', PullRequestState.merged),
      ('DECLINED', PullRequestState.declined),
      ('SUPERSEDED', PullRequestState.superseded),
    ]) {
      test('maps the state $apiState', () async {
        harness.adapter.onJson(
          'GET',
          pullRequestUrl(_repo, 42),
          fixture('pullrequest_detail')..['state'] = apiState,
        );

        expect((await repository.detail(_pullRequest)).state, state);
      });
    }

    for (final optional in [
      'description',
      'participants',
      'participants.state',
      'rendered',
      'rendered.title',
      'rendered.title.html',
      'rendered.description',
      'rendered.description.html',
    ]) {
      test('still maps the pull request without "$optional"', () async {
        harness.adapter.onJson(
          'GET',
          pullRequestUrl(_repo, 42),
          withoutKey(fixture('pullrequest_detail'), optional),
        );

        final detail = await repository.detail(_pullRequest);

        expect(detail.id, 42);
      });
    }

    test('without the destination repository it is a Server failure', () async {
      harness.adapter.onJson(
        'GET',
        pullRequestUrl(_repo, 42),
        withoutKey(fixture('pullrequest_detail'), 'destination.repository'),
      );

      await expectLater(
        repository.detail(_pullRequest),
        throwsA(isA<Server>()),
      );
    });
  });

  group('activity', () {
    test('maps comments, approvals, updates and change requests', () async {
      harness.adapter.onJson(
        'GET',
        activityUrl(_repo, 42),
        fixture('pullrequest_activity'),
      );

      final activity = await repository.activity(_pullRequest);

      expect(activity.map(_summaryOf), [
        (CommentActivity, 'Ana Author', DateTime.utc(2026, 12, 4, 15)),
        (ApprovalActivity, 'Bruno Builder', DateTime.utc(2026, 12, 4, 14)),
        (UpdateActivity, 'Ana Author', DateTime.utc(2026, 12, 4, 13)),
        (
          ChangesRequestedActivity,
          'Carla Critic',
          DateTime.utc(2026, 12, 3, 10),
        ),
      ]);
    });

    for (final (optional, shown) in [
      ('values.comment', 3),
      ('values.approval', 3),
      ('values.changes_requested', 3),
      ('values.update', 3),
    ]) {
      test('without "$optional" the other entries still show', () async {
        harness.adapter.onJson(
          'GET',
          activityUrl(_repo, 42),
          withoutKey(fixture('pullrequest_activity'), optional),
        );

        expect(await repository.activity(_pullRequest), hasLength(shown));
      });
    }
  });

  group('comments', () {
    test('maps replies, inline anchors, deletion and the web link', () async {
      harness.adapter.onJson(
        'GET',
        commentsUrl(_repo, 42),
        fixture('pullrequest_comments'),
      );

      final comments = await repository.comments(_pullRequest);
      final byId = {for (final comment in comments) comment.id: comment};

      expect(byId.keys, [101, 102, 90, 80, 70]);
      final reply = byId[102]!;
      expect(reply.parentId, 101);
      expect(reply.author, 'Ana Author');
      expect(reply.createdOn, DateTime.utc(2026, 12, 4, 14, 20));
      expect(reply.text, 'It registers the routes.');
      expect(
        (reply.inline?.path, reply.inline?.from, reply.inline?.to),
        ('lib/app.dart', null, 3),
      );
      expect(byId[80]!.inline, isNull);
      expect(byId[70]!.isDeleted, isTrue);
      expect(byId[80]!.isDeleted, isFalse);
    });

    const diffUrl =
        'https://api.bitbucket.org/2.0/repositories/acme/web-app/diff';
    for (final (form, codeHref) in [
      (
        'names the repository once',
        '$diffUrl/acme/web-app:aaaaaaaaaaaa..bbbbbbbbbbbb?path=lib%2Fapp.dart',
      ),
      (
        'names the repository on both sides',
        '$diffUrl/acme/web-app:aaaaaaaaaaaa..acme/web-app:bbbbbbbbbbbb'
            '?path=lib%2Fapp.dart',
      ),
    ]) {
      test('reads the revision from a code link that $form', () async {
        harness.adapter.onJson(
          'GET',
          commentsUrl(_repo, 42),
          _commentLinkedTo(codeHref),
        );

        final comment = (await repository.comments(_pullRequest)).single;

        expect(comment.revision, 'aaaaaaaaaaaa');
      });
    }

    test('a comment without a code link has no revision', () async {
      harness.adapter.onJson(
        'GET',
        commentsUrl(_repo, 42),
        fixture('pullrequest_comments'),
      );

      final comments = await repository.comments(_pullRequest);

      expect(comments.singleWhere((c) => c.id == 80).revision, isNull);
    });

    test('a comment with a resolution is resolved', () async {
      final payload = fixture('pullrequest_comments');
      ((payload['values'] as List<dynamic>).first
          as Map<String, dynamic>)['resolution'] = {
        'type': 'comment_resolution',
      };
      harness.adapter.onJson('GET', commentsUrl(_repo, 42), payload);

      final comments = await repository.comments(_pullRequest);

      expect(
        [
          for (final c in comments)
            if (c.isResolved) c.id,
        ],
        [101],
      );
    });

    for (final optional in [
      'values.deleted',
      'values.parent',
      'values.inline',
      'values.inline.from',
      'values.inline.to',
      'values.links',
      'values.links.code',
      'values.content.raw',
    ]) {
      test('still lists every comment without "$optional"', () async {
        harness.adapter.onJson(
          'GET',
          commentsUrl(_repo, 42),
          withoutKey(fixture('pullrequest_comments'), optional),
        );

        expect(await repository.comments(_pullRequest), hasLength(5));
      });
    }
  });

  group('diffstat', () {
    test('maps how each file changed, its paths and its line counts', () async {
      final payload = fixture('pullrequest_diffstat');
      (payload['values'] as List<dynamic>).add({
        'status': 'removed',
        'lines_added': 0,
        'lines_removed': 12,
        'old': {'path': 'lib/gone.dart'},
        'new': null,
      });
      harness.adapter.onJson('GET', diffstatUrl(_repo, 42), payload);

      final files = await repository.diffstat(_diff);

      expect(files.map(_fileSummaryOf), [
        (FileChange.modified, 'lib/app.dart', 'lib/app.dart', 3, 2),
        (FileChange.added, null, 'assets/logo.png', 0, 0),
        (FileChange.renamed, 'lib/old_name.dart', 'lib/new_name.dart', 0, 0),
        (
          FileChange.modified,
          'lib/generated.g.dart',
          'lib/generated.g.dart',
          2500,
          600,
        ),
        (FileChange.removed, 'lib/gone.dart', null, 0, 12),
      ]);
      expect(files.last.path, 'lib/gone.dart');
    });

    test('a file with neither path is a Server failure', () async {
      harness.adapter.onJson('GET', diffstatUrl(_repo, 42), {
        'values': [
          {'status': 'modified', 'lines_added': 1, 'lines_removed': 0},
        ],
      });

      await expectLater(repository.diffstat(_diff), throwsA(isA<Server>()));
    });

    for (final optional in [
      'values.lines_added',
      'values.lines_removed',
      'values.old',
    ]) {
      test('still lists every file without "$optional"', () async {
        harness.adapter.onJson(
          'GET',
          diffstatUrl(_repo, 42),
          withoutKey(fixture('pullrequest_diffstat'), optional),
        );

        expect(await repository.diffstat(_diff), hasLength(4));
      });
    }
  });

  group('buildStatus', () {
    for (final (states, combined) in [
      (<String>[], BuildStatus.none),
      (['SUCCESSFUL'], BuildStatus.successful),
      (['FAILED'], BuildStatus.failed),
      (['INPROGRESS'], BuildStatus.inProgress),
      (['STOPPED'], BuildStatus.stopped),
      (['SOMETHING_NEW'], BuildStatus.none),
      (['SUCCESSFUL', 'INPROGRESS', 'FAILED'], BuildStatus.failed),
    ]) {
      test('statuses $states combine to ${combined.name}', () async {
        harness.adapter.onJson('GET', statusesUrl(_repo, 42), {
          'values': [
            for (final state in states) {'state': state},
          ],
        });

        expect(await repository.buildStatus(_pullRequest), combined);
      });
    }
  });

  group('mergeOptions', () {
    test("maps the branch's strategies and default, leaving out strategies "
        'the app does not know', () async {
      harness.adapter.onJson('GET', branchUrl(_repo, 'main'), {
        'merge_strategies': ['merge_commit', 'squash', 'not_invented_yet'],
        'default_merge_strategy': 'squash',
      });

      final options = await repository.mergeOptions(_webApp, 'main');

      expect(options.allowed, [
        MergeStrategy.mergeCommit,
        MergeStrategy.squash,
      ]);
      expect(options.defaultStrategy, MergeStrategy.squash);
    });

    test('a branch name with a slash is one path segment', () async {
      harness.adapter.onJson(
        'GET',
        branchUrl(_repo, Uri.encodeComponent('release/1.0')),
        {
          'merge_strategies': ['fast_forward'],
        },
      );

      final options = await repository.mergeOptions(_webApp, 'release/1.0');

      expect(options.allowed, [MergeStrategy.fastForward]);
    });

    for (final (optional, allowed, defaultStrategy) in [
      ('merge_strategies', <MergeStrategy>[], MergeStrategy.squash),
      ('default_merge_strategy', [MergeStrategy.squash], null),
    ]) {
      test('still maps the options without "$optional"', () async {
        harness.adapter.onJson(
          'GET',
          branchUrl(_repo, 'main'),
          withoutKey({
            'merge_strategies': ['squash'],
            'default_merge_strategy': 'squash',
          }, optional),
        );

        final options = await repository.mergeOptions(_webApp, 'main');

        expect(options.allowed, allowed);
        expect(options.defaultStrategy, defaultStrategy);
      });
    }
  });

  group('buildChecks', () {
    test(
      'names each check and finds the pipeline number in its link',
      () async {
        final harness = HttpHarness();
        final repository = BitbucketPullRequestRepository(
          PageIterator(harness.coordinator),
          harness.coordinator,
        );
        harness.adapter.onJson('GET', buildChecksUrl(_repo, 42), {
          'values': [
            {
              'state': 'SUCCESSFUL',
              'name': 'Pipeline',
              'url': 'https://bitbucket.org/acme/web-app/pipelines/results/12',
            },
            {
              'state': 'FAILED',
              'key': 'sonar',
              'url': 'https://sonar.example.com/dashboard',
            },
            {'state': 'INPROGRESS'},
          ],
        });

        final checks = await repository.buildChecks(_pullRequest);

        expect(
          [
            for (final check in checks)
              (check.name, check.status, check.pipelineNumber),
          ],
          [
            ('Pipeline', BuildStatus.successful, 12),
            ('sonar', BuildStatus.failed, null),
            ('', BuildStatus.inProgress, null),
          ],
        );
      },
    );
  });
}
