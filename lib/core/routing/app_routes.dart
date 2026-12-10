import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:go_router/go_router.dart';

/// Typed routes (D-4): each path template exists once, and `location`
/// builds a concrete URL from typed arguments.
sealed class AppRoute {
  const new();

  String get location;
}

/// Shown while the stored session is read at cold start.
final class SplashRoute extends AppRoute {
  const new({this.from});

  static const path = '/splash';

  /// Where to go once the session is known.
  final String? from;

  @override
  String get location => _withFrom(path, from);
}

final class LoginRoute extends AppRoute {
  const new({this.from});

  static const path = '/login';

  /// Where to go after signing in.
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

  static const path = '/repos';

  @override
  String get location => path;
}

/// Tabs of the repository screen, addressed by a query parameter.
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

/// A repository's screen, pushed inside the Repositories destination.
final class RepoRoute extends AppRoute {
  const new(this.repository, {this.tab = RepoTab.pullRequests, this.branch});

  factory fromState(GoRouterState state) => RepoRoute(
    RepositoryRef(
      workspace: state.pathParameters[_workspace]!,
      slug: state.pathParameters[_repo]!,
    ),
    tab: RepoTab.fromParameter(state.uri.queryParameters[_tab]),
    branch: state.uri.queryParameters[_branch],
  );

  /// Relative to [RepositoriesRoute.path].
  static const childPath = ':$_workspace/:$_repo';
  static const _workspace = 'workspace';
  static const _repo = 'repo';
  static const _tab = 'tab';
  static const _branch = 'branch';

  final RepositoryRef repository;
  final RepoTab tab;

  /// The branch whose history the Commits tab shows; null for all.
  final String? branch;

  /// Segments are percent-encoded by `Uri`; the leading slash is added
  /// because `pathSegments` alone builds a relative path.
  @override
  String get location =>
      '/${Uri(pathSegments: [_repositoriesSegment, repository.workspace, repository.slug], queryParameters: _query.isEmpty ? null : _query)}';

  Map<String, String> get _query => {
    if (tab != RepoTab.pullRequests) _tab: tab.parameter,
    _branch: ?branch,
  };

  static final String _repositoriesSegment = RepositoriesRoute.path.substring(
    1,
  );
}

/// A pull request, shown without the bottom bar (full height for review).
final class PullRequestRoute extends AppRoute {
  const new(this.repository, this.id);

  factory fromState(GoRouterState state) => PullRequestRoute(
    RepositoryRef(
      workspace: state.pathParameters[_workspace]!,
      slug: state.pathParameters[_repo]!,
    ),
    int.parse(state.pathParameters[_id]!),
  );

  static const path = '/repos/:$_workspace/:$_repo/pull-requests/:$_id';
  static const _workspace = 'workspace';
  static const _repo = 'repo';
  static const _id = 'id';

  final RepositoryRef repository;
  final int id;

  @override
  String get location =>
      '/${Uri(pathSegments: ['repos', repository.workspace, repository.slug, 'pull-requests', '$id'])}';
}

/// A pull request's changed files, also without the bottom bar.
final class PullRequestDiffRoute extends AppRoute {
  const new(this.repository, this.id);

  factory fromState(GoRouterState state) {
    final pullRequest = PullRequestRoute.fromState(state);
    return PullRequestDiffRoute(pullRequest.repository, pullRequest.id);
  }

  static const path = '${PullRequestRoute.path}/diff';

  final RepositoryRef repository;
  final int id;

  @override
  String get location => '${PullRequestRoute(repository, id).location}/diff';
}

/// A commit with its diff, without the bottom bar.
final class CommitRoute extends AppRoute {
  const new(this.repository, this.hash);

  factory fromState(GoRouterState state) => CommitRoute(
    RepositoryRef(
      workspace: state.pathParameters[_workspace]!,
      slug: state.pathParameters[_repo]!,
    ),
    state.pathParameters[_hash]!,
  );

  static const path = '/repos/:$_workspace/:$_repo/commits/:$_hash';
  static const _workspace = 'workspace';
  static const _repo = 'repo';
  static const _hash = 'hash';

  final RepositoryRef repository;
  final String hash;

  @override
  String get location =>
      '/${Uri(pathSegments: ['repos', repository.workspace, repository.slug, 'commits', hash])}';
}

/// A pipeline run with its steps, without the bottom bar.
final class PipelineRunRoute extends AppRoute {
  const new(this.repository, this.uuid);

  factory fromState(GoRouterState state) => PipelineRunRoute(
    RepositoryRef(
      workspace: state.pathParameters[_workspace]!,
      slug: state.pathParameters[_repo]!,
    ),
    state.pathParameters[_uuid]!,
  );

  static const path = '/repos/:$_workspace/:$_repo/pipelines/:$_uuid';
  static const _workspace = 'workspace';
  static const _repo = 'repo';
  static const _uuid = 'uuid';

  final RepositoryRef repository;

  /// As the API gives it, braces included.
  final String uuid;

  @override
  String get location =>
      '/${Uri(pathSegments: ['repos', repository.workspace, repository.slug, 'pipelines', uuid])}';
}

/// The log of one step of a run.
final class StepLogRoute extends AppRoute {
  const new(this.repository, this.runUuid, this.stepUuid);

  factory fromState(GoRouterState state) {
    final run = PipelineRunRoute.fromState(state);
    return StepLogRoute(run.repository, run.uuid, state.pathParameters[_step]!);
  }

  static const path = '${PipelineRunRoute.path}/steps/:$_step';
  static const _step = 'step';

  final RepositoryRef repository;
  final String runUuid;
  final String stepUuid;

  @override
  String get location =>
      '${PipelineRunRoute(repository, runUuid).location}/'
      '${Uri(pathSegments: ['steps', stepUuid])}';
}

/// The Pipelines destination: runs of pinned repositories.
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

const fromParameter = 'from';

String _withFrom(String path, String? from) => Uri(
  path: path,
  queryParameters: from == null ? null : {fromParameter: from},
).toString();

/// The screen for a `bitbucket.org` web address, or null when the app has
/// none for it (DD10): the caller then leaves it to the browser.
///
/// Pull requests (also `/diff` and other sub-pages), commits and the
/// repository with its tabs are mapped. A Pipelines result page is not: its
/// address carries the build number and the API wants the run's uuid, so it
/// lands on the repository's Pipelines tab.
AppRoute? routeForBitbucketUrl(Uri url) {
  final isBitbucket =
      url.isScheme('https') && _bitbucketHosts.contains(url.host.toLowerCase());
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

const _bitbucketHosts = {'bitbucket.org', 'www.bitbucket.org'};

/// First path segments of bitbucket.org pages that are not a workspace.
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
