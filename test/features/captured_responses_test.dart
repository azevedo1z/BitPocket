import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/features/auth/data/user_dto.dart';
import 'package:bitpocket/features/commits/data/bitbucket_commit_repository.dart';
import 'package:bitpocket/features/pipelines/data/bitbucket_pipeline_repository.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pull_requests/data/bitbucket_pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/repositories/data/bitbucket_workspace_repository.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/bitbucket_routes.dart';
import '../support/fixtures.dart';
import '../support/http_harness.dart';

/// The hand-written fixtures tell the tests' story; the captured ones are
/// what Bitbucket really sends. These tests tie the two together: the app
/// parses the real shapes, and the story never uses a key Bitbucket does
/// not send.
void main() {
  const repo = 'acme/repo-2';
  const repoRef = RepositoryRef(workspace: 'acme', slug: 'repo-2');
  const me = '{00000000-0000-4000-8000-000000000001}';
  const id = 1;

  late HttpHarness harness;
  late BitbucketPullRequestRepository pullRequests;

  setUp(() {
    harness = HttpHarness();
    pullRequests = BitbucketPullRequestRepository(
      PageIterator(harness.coordinator),
      harness.coordinator,
    );
  });

  group('the app parses what Bitbucket really sends:', () {
    test('the signed-in user', () {
      expect(UserDto.fromJson(captured('user')).displayName, 'User 1');
    });

    test('workspaces and their repositories', () async {
      final workspaces = BitbucketWorkspaceRepository(
        PageIterator(harness.coordinator),
      );
      harness.adapter
        ..onJson('GET', workspacesUrl, captured('user_workspaces'))
        ..onJson('GET', repositoriesUrl('acme'), captured('repositories'));

      final found = await workspaces.workspaces();
      final repositories = await workspaces.repositories(found.single);

      expect(found, const [Workspace(slug: 'acme')]);
      expect(repositories, hasLength(4));
      expect(repositories.first.workspaceName, 'Acme');
    });

    test('the open, reviewing and authored lists', () async {
      harness.adapter
        ..onJson('GET', openPullRequestsUrl(repo), captured('open_list'))
        ..onJson('GET', reviewingUrl(repo, me), captured('reviewing'))
        ..onJson('GET', authoredUrl('acme', me), captured('authored'));

      expect(await pullRequests.openPullRequests(repoRef), hasLength(4));
      expect(await pullRequests.reviewing(repoRef, userUuid: me), hasLength(4));
      expect(await pullRequests.authoredBy('acme', userUuid: me), hasLength(1));
    });

    for (final (state, expected) in [
      ('open', PullRequestState.open),
      ('merged', PullRequestState.merged),
      ('declined', PullRequestState.declined),
    ]) {
      test('a pull request that is $state, with its activity, comments, '
          'changed files and builds', () async {
        harness.adapter
          ..onJson('GET', pullRequestUrl(repo, id), captured('detail_$state'))
          ..onJson('GET', activityUrl(repo, id), captured('activity_$state'))
          ..onJson('GET', commentsUrl(repo, id), captured('comments_$state'))
          ..onJson('GET', diffstatUrl(repo, id), captured('diffstat_$state'))
          ..onJson('GET', statusesUrl(repo, id), captured('statuses_$state'));

        final detail = await pullRequests.detail(repoRef, id);
        final comments = await pullRequests.comments(repoRef, id);

        expect(detail.state, expected);
        expect(await pullRequests.activity(repoRef, id), hasLength(12));
        expect(comments, hasLength(greaterThanOrEqualTo(12)));
        expect(
          await pullRequests.diffstat(
            const DiffSource.pullRequest(repoRef, id),
          ),
          hasLength(6),
        );
        await pullRequests.buildStatus(repoRef, id);
      });
    }

    test('every inline comment carries the revision it was made on and its '
        'web link', () async {
      harness.adapter.onJson(
        'GET',
        commentsUrl(repo, id),
        captured('comments_open'),
      );

      final inline = [
        for (final comment in await pullRequests.comments(repoRef, id))
          if (comment.inline != null) comment,
      ];

      expect(inline, isNotEmpty);
      expect(inline.where((comment) => comment.revision == null), isEmpty);
      expect(inline.where((comment) => comment.webUrl == null), isEmpty);
      expect(inline, everyElement(isA<PullRequestComment>()));
    });

    test('pipeline runs, one run and its steps', () async {
      const uuid = '{00000000-0000-4000-8000-000000000001}';
      final pipelines = BitbucketPipelineRepository(
        PageIterator(harness.coordinator),
        harness.coordinator,
      );
      harness.adapter
        ..onJson('GET', pipelinesUrl(repo), captured('pipelines'))
        ..onJson('GET', pipelineUrl(repo, uuid), captured('pipeline'))
        ..onJson('GET', pipelineStepsUrl(repo, uuid), captured('steps'));

      final runs = await pipelines.runs(repoRef);
      final run = await pipelines.run(repoRef, uuid);
      final steps = await pipelines.steps(repoRef, uuid);

      expect(runs, hasLength(6));
      expect(
        runs.where((run) => run.status == PipelineStatus.unknown),
        isEmpty,
      );
      expect(runs.where((run) => run.target is UnknownTarget), isEmpty);
      expect(run.duration, isNotNull);
      expect(
        steps.map((step) => step.status),
        everyElement(isNot(PipelineStatus.unknown)),
      );
    });

    test('commits, one commit and branches', () async {
      final commits = BitbucketCommitRepository(
        PageIterator(harness.coordinator),
        harness.coordinator,
      );
      final hash = captured('commit')['hash'] as String;
      harness.adapter
        ..onJson('GET', commitsUrl(repo), captured('commits'))
        ..onJson('GET', commitUrl(repo, hash), captured('commit'))
        ..onJson('GET', branchesUrl(repo), captured('branches'));

      final history = await commits.commits(repoRef);
      final branches = await commits.branches(repoRef);

      expect(history.commits, hasLength(5));
      expect(
        [...history.commits, for (final branch in branches) branch.head].where(
          (commit) => commit.author.isEmpty || commit.author.contains('@'),
        ),
        isEmpty,
      );
      expect((await commits.commit(repoRef, hash)).hash, hash);
      expect(branches, hasLength(5));
    });

    test('the merge strategies of a branch', () async {
      harness.adapter.onJson(
        'GET',
        branchUrl(repo, 'main'),
        captured('branch_merge'),
      );

      final options = await pullRequests.mergeOptions(repoRef, 'main');

      expect(options.allowed, hasLength(6));
      expect(options.preselected, MergeStrategy.mergeCommit);
    });
  });

  group('a hand-written fixture uses no key Bitbucket does not send:', () {
    const realShapesOf = {
      'user': ['user'],
      'user_workspaces': ['user_workspaces'],
      'repositories_acme': ['repositories'],
      'repositories_acme_page2': ['repositories'],
      'repositories_globex': ['repositories'],
      'pullrequests_open': ['open_list'],
      'pullrequests_reviewing': ['reviewing', 'authored'],
      'pullrequest_detail': ['detail_open', 'detail_merged', 'detail_declined'],
      'pullrequest_activity': [
        'activity_open',
        'activity_merged',
        'activity_declined',
      ],
      'pullrequest_comments': [
        'comments_open',
        'comments_merged',
        'comments_declined',
      ],
      'pullrequest_diffstat': [
        'diffstat_open',
        'diffstat_merged',
        'diffstat_declined',
      ],
    };

    for (final MapEntry(key: story, value: real) in realShapesOf.entries) {
      test(story, () {
        final sent = {
          // Paging keys are Bitbucket's own; captures are trimmed of `next`.
          'next',
          for (final name in real) ...keyPathsOf(captured(name)),
        };

        expect(keyPathsOf(fixture(story)).difference(sent), isEmpty);
      });
    }
  });
}
