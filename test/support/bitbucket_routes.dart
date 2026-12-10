import 'package:bitpocket/features/commits/data/commit_dtos.dart';
import 'package:bitpocket/features/pipelines/data/pipeline_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/diff_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_detail_dtos.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_dtos.dart';
import 'package:bitpocket/features/repositories/data/repository_dtos.dart';
import 'package:bitpocket/features/settings/application/account_avatar.dart';

const workspacesUrl = 'user/workspaces?pagelen=100';

final String accountAvatarUrl = _url('user', {'fields': accountAvatarFields});

String _url(String path, Map<String, String> query) =>
    Uri(path: path, queryParameters: query).toString();

String repositoriesUrl(String workspace, {int? page}) =>
    _url('repositories/$workspace', {
      'pagelen': '100',
      'fields': repositoryFields,
      if (page != null) 'page': '$page',
    });

String openPullRequestsUrl(String fullName) =>
    _url('repositories/$fullName/pullrequests', {
      'state': 'OPEN',
      'pagelen': '50',
      'sort': '-updated_on',
      'fields': pullRequestReviewFields,
    });

String reviewingUrl(String fullName, String userUuid) =>
    _url('repositories/$fullName/pullrequests', {
      'q': 'state="OPEN" AND reviewers.uuid="$userUuid"',
      'pagelen': '50',
      'fields': pullRequestReviewFields,
    });

String authoredUrl(String workspace, String userUuid) => _url(
  'workspaces/$workspace/pullrequests/${Uri.encodeComponent(userUuid)}',
  {'state': 'OPEN', 'pagelen': '50', 'fields': pullRequestReviewFields},
);

String buildChecksUrl(String fullName, int id) => _url(
  'repositories/$fullName/pullrequests/$id/statuses',
  {'pagelen': '100', 'fields': buildCheckFields},
);

String statusesUrl(String fullName, int id) => _url(
  'repositories/$fullName/pullrequests/$id/statuses',
  {'pagelen': '100', 'fields': buildStatusFields},
);

String pullRequestUrl(String fullName, int id) => _url(
  'repositories/$fullName/pullrequests/$id',
  {'fields': pullRequestDetailFields},
);

String activityUrl(String fullName, int id) => _url(
  'repositories/$fullName/pullrequests/$id/activity',
  {'pagelen': '50', 'fields': activityFields},
);

String pullRequestActionUrl(String fullName, int id, String action) =>
    'repositories/$fullName/pullrequests/$id/$action';

String branchUrl(String fullName, String branch) => _url(
  'repositories/$fullName/refs/branches/$branch',
  {'fields': branchMergeFields},
);

String diffstatUrl(String fullName, int id) => _url(
  'repositories/$fullName/pullrequests/$id/diffstat',
  {'pagelen': '500', 'fields': diffstatFields},
);

String fileDiffUrl(String fullName, int id, String path) =>
    _url('repositories/$fullName/pullrequests/$id/diff', {'path': path});

String commentsUrl(String fullName, int id) => _url(
  'repositories/$fullName/pullrequests/$id/comments',
  {'pagelen': '100', 'fields': commentFields},
);

String pipelinesUrl(String fullName) => _url(
  'repositories/$fullName/pipelines',
  {'sort': '-created_on', 'pagelen': '20', 'fields': pipelineRunsFields},
);

String _pipelinePath(String fullName, String uuid) =>
    'repositories/$fullName/pipelines/${Uri.encodeComponent(uuid)}';

String pipelineUrl(String fullName, String uuid) =>
    _url(_pipelinePath(fullName, uuid), {'fields': pipelineRunFields});

String pipelineStepsUrl(String fullName, String uuid) => _url(
  '${_pipelinePath(fullName, uuid)}/steps',
  {'pagelen': '100', 'fields': pipelineStepsFields},
);

String stepLogUrl(String fullName, String runUuid, String stepUuid) =>
    '${_pipelinePath(fullName, runUuid)}/steps/'
    '${Uri.encodeComponent(stepUuid)}/log';

String commitsUrl(String fullName, {String? branch}) => _url(
  'repositories/$fullName/commits',
  {'pagelen': '30', 'fields': commitsFields, 'include': ?branch},
);

String commitUrl(String fullName, String hash) =>
    _url('repositories/$fullName/commit/$hash', {'fields': commitFields});

String branchesUrl(String fullName, {String query = ''}) =>
    _url('repositories/$fullName/refs/branches', {
      'pagelen': '100',
      'sort': '-target.date',
      'fields': branchesFields,
      if (query.isNotEmpty)
        'q': 'name ~ "${query.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"',
    });

String commitDiffstatUrl(String fullName, String hash) => _url(
  'repositories/$fullName/diffstat/$hash',
  {'pagelen': '500', 'fields': diffstatFields},
);

String commitFileDiffUrl(String fullName, String hash, String path) =>
    _url('repositories/$fullName/diff/$hash', {'path': path});
