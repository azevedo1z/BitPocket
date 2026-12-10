import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_paths.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/features/pull_requests/data/diff_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/file_diff_parser.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_detail_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_dtos.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

class BitbucketPullRequestRepository implements PullRequestRepository {
  const new(this._pages, this._coordinator);

  static const _pageLength = '50';
  static const _statusPageLength = '100';
  static const _diffstatPageLength = '500';
  static const _commentPageLength = '100';

  final PageIterator _pages;
  final RequestCoordinator _coordinator;

  @override
  Future<List<PullRequestSummary>> openPullRequests(RepositoryRef repository) =>
      _list('${repositoryPath(repository)}/pullrequests', {
        'state': 'OPEN',
        'pagelen': _pageLength,
        'sort': '-updated_on',
        'fields': pullRequestReviewFields,
      });

  @override
  Future<List<PullRequestSummary>> reviewing(
    RepositoryRef repository, {
    required String userUuid,
  }) => _list('${repositoryPath(repository)}/pullrequests', {
    'q': 'state="OPEN" AND reviewers.uuid="$userUuid"',
    'pagelen': _pageLength,
    'fields': pullRequestReviewFields,
  });

  @override
  Future<List<PullRequestSummary>> authoredBy(
    String workspace, {
    required String userUuid,
  }) => _list(
    'workspaces/${Uri.encodeComponent(workspace)}/pullrequests/'
    '${Uri.encodeComponent(userUuid)}',
    {
      'state': 'OPEN',
      'pagelen': _pageLength,
      'fields': pullRequestReviewFields,
    },
  );

  @override
  Future<BuildStatus> buildStatus(PullRequestKey pullRequest) async {
    final checks = await _checks(pullRequest, fields: buildStatusFields);
    return BuildStatus.combine(checks.map((check) => check.status));
  }

  @override
  Future<List<BuildCheck>> buildChecks(PullRequestKey pullRequest) =>
      _checks(pullRequest, fields: buildCheckFields);

  Future<List<BuildCheck>> _checks(
    PullRequestKey pullRequest, {
    required String fields,
  }) async {
    final page = await _pages.page(
      '${_pullRequestPath(pullRequest)}/statuses',
      BuildCheckDto.fromJson,
      query: {'pagelen': _statusPageLength, 'fields': fields},
    );
    return [for (final check in page.items) check.toEntity()];
  }

  @override
  Future<PullRequestDetail> detail(PullRequestKey pullRequest) async {
    final json = await _coordinator.getJson(
      _pullRequestPath(pullRequest),
      query: {'fields': pullRequestDetailFields},
    );
    final dto = parseOrServerFailure(json, PullRequestDetailDto.fromJson);
    return _orServerFailure<PullRequestDetail>(dto.toEntity);
  }

  @override
  Future<List<ActivityEntry>> activity(PullRequestKey pullRequest) async {
    final page = await _pages.page(
      '${_pullRequestPath(pullRequest)}/activity',
      ActivityDto.fromJson,
      query: {'pagelen': _pageLength, 'fields': activityFields},
    );
    return [for (final item in page.items) ?item.toEntity()];
  }

  @override
  Future<void> approve(PullRequestKey pullRequest) =>
      _coordinator.postJson('${_pullRequestPath(pullRequest)}/approve');

  @override
  Future<void> unapprove(PullRequestKey pullRequest) =>
      _coordinator.delete('${_pullRequestPath(pullRequest)}/approve');

  @override
  Future<void> requestChanges(PullRequestKey pullRequest) =>
      _coordinator.postJson('${_pullRequestPath(pullRequest)}/request-changes');

  @override
  Future<void> removeChangeRequest(PullRequestKey pullRequest) =>
      _coordinator.delete('${_pullRequestPath(pullRequest)}/request-changes');

  @override
  Future<void> decline(PullRequestKey pullRequest) =>
      _coordinator.postJson('${_pullRequestPath(pullRequest)}/decline');

  @override
  Future<void> merge(PullRequestKey pullRequest, MergeStrategy strategy) =>
      _coordinator.postJson(
        '${_pullRequestPath(pullRequest)}/merge',
        body: {'type': 'pullrequest', 'merge_strategy': strategy.apiName},
      );

  @override
  Future<MergeOptions> mergeOptions(
    RepositoryRef repository,
    String branch,
  ) async {
    final json = await _coordinator.getJson(
      '${repositoryPath(repository)}/refs/branches/'
      '${Uri.encodeComponent(branch)}',
      query: {'fields': branchMergeFields},
    );
    return parseOrServerFailure(json, BranchMergeDto.fromJson).toEntity();
  }

  @override
  Future<List<DiffFile>> diffstat(DiffSource source) async {
    final files = await _pages.all(
      _diffPath(source, 'diffstat'),
      DiffstatDto.fromJson,
      query: {'pagelen': _diffstatPageLength, 'fields': diffstatFields},
    );
    return _orServerFailure<List<DiffFile>>(
      () => [for (final file in files) file.toEntity()],
    );
  }

  @override
  Future<FileDiff> fileDiff(DiffSource source, String path) async =>
      parseFileDiff(
        await _coordinator.getText(
          _diffPath(source, 'diff'),
          query: {'path': path},
        ),
      );

  static String _diffPath(DiffSource source, String endpoint) =>
      switch (source) {
        PullRequestDiff(:final pullRequest) =>
          '${_pullRequestPath(pullRequest)}/$endpoint',
        CommitDiff(:final repository, :final hash) =>
          '${repositoryPath(repository)}/$endpoint/'
              '${Uri.encodeComponent(hash)}',
      };

  @override
  Future<List<PullRequestComment>> comments(PullRequestKey pullRequest) async {
    final comments = await _pages.all(
      '${_pullRequestPath(pullRequest)}/comments',
      CommentDto.fromJson,
      query: {'pagelen': _commentPageLength, 'fields': commentFields},
    );
    return [for (final comment in comments) comment.toEntity()];
  }

  @override
  Future<void> addComment(
    PullRequestKey pullRequest, {
    required String text,
    InlineAnchor? inline,
    int? parentId,
  }) => _coordinator.postJson(
    '${_pullRequestPath(pullRequest)}/comments',
    body: {
      'content': {'raw': text},
      if (inline != null)
        'inline': {
          'path': inline.path,
          if (inline.to != null) 'to': inline.to,
          if (inline.from != null) 'from': inline.from,
        },
      if (parentId != null) 'parent': {'id': parentId},
    },
  );

  @override
  Future<void> resolveThread(PullRequestKey pullRequest, int commentId) =>
      _coordinator.postJson(_resolvePath(pullRequest, commentId));

  @override
  Future<void> unresolveThread(PullRequestKey pullRequest, int commentId) =>
      _coordinator.delete(_resolvePath(pullRequest, commentId));

  static String _resolvePath(PullRequestKey pullRequest, int comment) =>
      '${_pullRequestPath(pullRequest)}/comments/$comment/resolve';

  static String _pullRequestPath(PullRequestKey pullRequest) {
    final (repository, id) = pullRequest;
    return '${repositoryPath(repository)}/pullrequests/$id';
  }

  Future<List<PullRequestSummary>> _list(
    String path,
    Map<String, Object> query,
  ) async {
    final pullRequests = await _pages.all(
      path,
      PullRequestSummaryDto.fromJson,
      query: query,
    );
    return _orServerFailure<List<PullRequestSummary>>(
      () => [for (final dto in pullRequests) dto.toEntity()],
    );
  }

  static T _orServerFailure<T>(T Function() map) {
    try {
      return map();
    } on FormatException {
      throw const Server();
    }
  }
}
