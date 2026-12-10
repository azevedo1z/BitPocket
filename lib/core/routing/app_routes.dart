import 'package:bitpocket/core/domain/bitbucket_site.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

sealed class AppRoute {
  const new();

  String get location;
}

final class SplashRoute extends AppRoute {
  const new({this.from});

  static const path = '/splash';

  final String? from;

  @override
  String get location => _withFrom(path, from);
}

final class LoginRoute extends AppRoute {
  const new({this.from});

  static const path = '/login';

  final String? from;

  @override
  String get location => _withFrom(path, from);
}

final class InboxRoute extends AppRoute {
  const new();

  static const path = '/inbox';

  @override
  String get location => path;
}

final class RepositoriesRoute extends AppRoute {
  const new();

  static const path = '/$_repositoriesSegment';

  @override
  String get location => path;
}

enum RepoTab {
  pullRequests('pull-requests'),
  pipelines('pipelines'),
  commits('commits'),
  branches('branches');

  new(this.parameter);

  final String parameter;

  static RepoTab fromParameter(String? value) => values.firstWhere(
    (tab) => tab.parameter == value,
    orElse: () => pullRequests,
  );
}

final class RepoRoute extends AppRoute {
  const new(this.repository, {this.tab = RepoTab.pullRequests, this.branch});

  factory fromState(GoRouterState state) => RepoRoute(
    _repositoryOf(state),
    tab: RepoTab.fromParameter(state.uri.queryParameters[_tab]),
    branch: state.uri.queryParameters[_branch],
  );

  static const childPath = ':$_workspaceParameter/:$_repositoryParameter';
  static const _tab = 'tab';
  static const _branch = 'branch';

  final RepositoryRef repository;
  final RepoTab tab;

  final String? branch;

  @override
  String get location => _repositoryLocation(repository, const [], _query);

  Map<String, String> get _query => {
    if (tab != RepoTab.pullRequests) _tab: tab.parameter,
    _branch: ?branch,
  };
}

final class PullRequestRoute extends AppRoute {
  const new(this.repository, this.id);

  factory fromState(GoRouterState state) => PullRequestRoute(
    _repositoryOf(state),
    int.parse(state.pathParameters[_id]!),
  );

  static const path = '$_repositoryPath/$_pullRequestsSegment/:$_id';
  static const _id = 'id';

  static String? redirectMalformedId(
    BuildContext context,
    GoRouterState state,
  ) => int.tryParse(state.pathParameters[_id] ?? '') == null
      ? InboxRoute.path
      : null;

  final RepositoryRef repository;
  final int id;

  @override
  String get location =>
      _repositoryLocation(repository, [_pullRequestsSegment, '$id']);
}

final class PullRequestDiffRoute extends AppRoute {
  const new(this.repository, this.id);

  factory fromState(GoRouterState state) {
    final pullRequest = PullRequestRoute.fromState(state);
    return PullRequestDiffRoute(pullRequest.repository, pullRequest.id);
  }

  static const path = '${PullRequestRoute.path}/$_diffSegment';

  final RepositoryRef repository;
  final int id;

  @override
  String get location => _repositoryLocation(repository, [
    _pullRequestsSegment,
    '$id',
    _diffSegment,
  ]);
}

final class CommitRoute extends AppRoute {
  const new(this.repository, this.hash);

  factory fromState(GoRouterState state) =>
      CommitRoute(_repositoryOf(state), state.pathParameters[_hash]!);

  static const path = '$_repositoryPath/$_commitsSegment/:$_hash';
  static const _hash = 'hash';

  final RepositoryRef repository;
  final String hash;

  @override
  String get location =>
      _repositoryLocation(repository, [_commitsSegment, hash]);
}

final class PipelineRunRoute extends AppRoute {
  const new(this.repository, this.uuid);

  factory fromState(GoRouterState state) =>
      PipelineRunRoute(_repositoryOf(state), state.pathParameters[_uuid]!);

  static const path = '$_repositoryPath/$_pipelinesSegment/:$_uuid';
  static const _uuid = 'uuid';

  final RepositoryRef repository;

  final String uuid;

  @override
  String get location =>
      _repositoryLocation(repository, [_pipelinesSegment, uuid]);
}

final class StepLogRoute extends AppRoute {
  const new(this.repository, this.runUuid, this.stepUuid);

  factory fromState(GoRouterState state) {
    final run = PipelineRunRoute.fromState(state);
    return StepLogRoute(run.repository, run.uuid, state.pathParameters[_step]!);
  }

  static const path = '${PipelineRunRoute.path}/$_stepsSegment/:$_step';
  static const _step = 'step';

  final RepositoryRef repository;
  final String runUuid;
  final String stepUuid;

  @override
  String get location => _repositoryLocation(repository, [
    _pipelinesSegment,
    runUuid,
    _stepsSegment,
    stepUuid,
  ]);
}

final class PipelinesRoute extends AppRoute {
  const new();

  static const path = '/pipelines';

  @override
  String get location => path;
}

final class SettingsRoute extends AppRoute {
  const new();

  static const path = '/settings';

  @override
  String get location => path;
}

const returnLocationParameter = 'from';

const _repositoriesSegment = 'repos';
const _pullRequestsSegment = 'pull-requests';
const _diffSegment = 'diff';
const _commitsSegment = 'commits';
const _pipelinesSegment = 'pipelines';
const _stepsSegment = 'steps';
const _workspaceParameter = 'workspace';
const _repositoryParameter = 'repo';
const _repositoryPath =
    '/$_repositoriesSegment/:$_workspaceParameter/:$_repositoryParameter';

RepositoryRef _repositoryOf(GoRouterState state) => RepositoryRef(
  workspace: state.pathParameters[_workspaceParameter]!,
  slug: state.pathParameters[_repositoryParameter]!,
);

String _repositoryLocation(
  RepositoryRef repository, [
  List<String> rest = const [],
  Map<String, String> query = const {},
]) {
  final uri = Uri(
    pathSegments: [
      _repositoriesSegment,
      repository.workspace,
      repository.slug,
      ...rest,
    ],
    queryParameters: query.isEmpty ? null : query,
  );
  return '/$uri';
}

String _withFrom(String path, String? from) => Uri(
  path: path,
  queryParameters: from == null ? null : {returnLocationParameter: from},
).toString();

AppRoute? routeForBitbucketUrl(Uri url) {
  final isBitbucket = url.isScheme('https') && isBitbucketHost(url.host);
  final segments = [
    for (final segment in url.pathSegments)
      if (segment.isNotEmpty) segment,
  ];
  if (!isBitbucket || segments.length < 2) return null;
  if (_notWorkspaces.contains(segments.first)) return null;

  final repository = RepositoryRef(workspace: segments[0], slug: segments[1]);
  return switch (segments.sublist(2)) {
    [] => RepoRoute(repository),
    ['pull-requests'] => RepoRoute(repository),
    ['pull-requests', final id, ...final rest] => switch (int.tryParse(id)) {
      null => null,
      final number when rest.firstOrNull == 'diff' => PullRequestDiffRoute(
        repository,
        number,
      ),
      final number => PullRequestRoute(repository, number),
    },
    ['commits'] => RepoRoute(repository, tab: RepoTab.commits),
    ['commits', 'branch', ...final name] when name.isNotEmpty => RepoRoute(
      repository,
      tab: RepoTab.commits,
      branch: name.join('/'),
    ),
    ['commits', final hash] when _commitHash.hasMatch(hash) => CommitRoute(
      repository,
      hash,
    ),
    ['branches'] => RepoRoute(repository, tab: RepoTab.branches),
    ['pipelines', ...] => RepoRoute(repository, tab: RepoTab.pipelines),
    _ => null,
  };
}

const _notWorkspaces = {
  'account',
  'dashboard',
  'workspaces',
  'snippets',
  'site',
  'product',
  'repo',
  'socialauth',
  'api',
};

final _commitHash = RegExp(r'^[0-9a-fA-F]{7,40}$');
