import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_paths.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/features/pull_requests/data/diff_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_detail_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_dtos.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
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
  Future<BuildStatus> buildStatus(RepositoryRef repository, int id) async {
    final page = await _pages.page(
      '${repositoryPath(repository)}/pullrequests/$id/statuses',
      BuildStatusDto.fromJson,
      query: {'pagelen': _statusPageLength, 'fields': buildStatusFields},
    );
    return BuildStatus.combine(page.items.map((status) => status.toEntity()));
  }

  @override
  Future<List<BuildCheck>> buildChecks(RepositoryRef repository, int id) async {
    final page = await _pages.page(
      '${repositoryPath(repository)}/pullrequests/$id/statuses',
      BuildCheckDto.fromJson,
      query: {'pagelen': _statusPageLength, 'fields': buildCheckFields},
    );
    return [for (final check in page.items) check.toEntity()];
  }

  @override
  Future<PullRequestDetail> detail(RepositoryRef repository, int id) async {
    final json = await _coordinator.getJson(
      _pullRequestPath(repository, id),
      query: {'fields': pullRequestDetailFields},
    );
    final dto = parseOrServerFailure(json, PullRequestDetailDto.fromJson);
    try {
      return dto.toEntity();
    } on FormatException {
      throw const Server();
    }
  }

  @override
  Future<List<ActivityEntry>> activity(RepositoryRef repository, int id) async {
    final page = await _pages.page(
      '${_pullRequestPath(repository, id)}/activity',
      ActivityDto.fromJson,
      query: {'pagelen': _pageLength, 'fields': activityFields},
    );
    return [for (final item in page.items) ?item.toEntity()];
  }

  @override
  Future<void> approve(RepositoryRef repository, int id) =>
      _coordinator.postJson('${_pullRequestPath(repository, id)}/approve');

  @override
  Future<void> unapprove(RepositoryRef repository, int id) =>
      _coordinator.delete('${_pullRequestPath(repository, id)}/approve');

  @override
  Future<void> requestChanges(RepositoryRef repository, int id) => _coordinator
      .postJson('${_pullRequestPath(repository, id)}/request-changes');

  @override
  Future<void> removeChangeRequest(RepositoryRef repository, int id) =>
      _coordinator.delete(
        '${_pullRequestPath(repository, id)}/request-changes',
      );

  @override
  Future<void> decline(RepositoryRef repository, int id) =>
      _coordinator.postJson('${_pullRequestPath(repository, id)}/decline');

  @override
  Future<void> merge(
    RepositoryRef repository,
    int id,
    MergeStrategy strategy,
  ) => _coordinator.postJson(
    '${_pullRequestPath(repository, id)}/merge',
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
    return [for (final file in files) file.toEntity()];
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
        PullRequestDiff(:final repository, :final id) =>
          '${_pullRequestPath(repository, id)}/$endpoint',
        CommitDiff(:final repository, :final hash) =>
          '${repositoryPath(repository)}/$endpoint/'
              '${Uri.encodeComponent(hash)}',
      };

  @override
  Future<List<PullRequestComment>> comments(
    RepositoryRef repository,
    int id,
  ) async {
    final comments = await _pages.all(
      '${_pullRequestPath(repository, id)}/comments',
      CommentDto.fromJson,
      query: {'pagelen': _commentPageLength, 'fields': commentFields},
    );
    return [for (final comment in comments) comment.toEntity()];
  }

  @override
  Future<void> addComment(
    RepositoryRef repository,
    int id, {
    required String text,
    InlineAnchor? inline,
    int? parentId,
  }) => _coordinator.postJson(
    '${_pullRequestPath(repository, id)}/comments',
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
  Future<void> resolveThread(RepositoryRef repository, int id, int commentId) =>
      _coordinator.postJson(_resolvePath(repository, id, commentId));

  @override
  Future<void> unresolveThread(
    RepositoryRef repository,
    int id,
    int commentId,
  ) => _coordinator.delete(_resolvePath(repository, id, commentId));

  static String _resolvePath(RepositoryRef repository, int id, int comment) =>
      '${_pullRequestPath(repository, id)}/comments/$comment/resolve';

  static String _pullRequestPath(RepositoryRef repository, int id) =>
      '${repositoryPath(repository)}/pullrequests/$id';

  Future<List<PullRequestSummary>> _list(
    String path,
    Map<String, Object> query,
  ) async {
    final pullRequests = await _pages.all(
      path,
      PullRequestSummaryDto.fromJson,
      query: query,
    );
    try {
      return [for (final dto in pullRequests) dto.toEntity()];
    } on FormatException {
      throw const Server();
    }
  }
}
