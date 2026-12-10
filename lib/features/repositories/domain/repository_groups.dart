import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';

sealed class RepositoryGroup {
  const new(this.repositories);

  final List<Repository> repositories;
}

final class PinnedGroup extends RepositoryGroup {
  const new(super.repositories);
}

final class WorkspaceGroup extends RepositoryGroup {
  const new(this.workspaceName, super.repositories);

  final String workspaceName;
}

List<Repository> sortedByName(Iterable<Repository> repositories) =>
    _sortedIgnoringCase(repositories, (repository) => repository.name);

List<RepositoryGroup> groupRepositories(
  List<Repository> sortedRepositories, {
  required Set<RepositoryRef> pinned,
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  final pinnedRepositories = <Repository>[];
  final byWorkspace = <String, List<Repository>>{};
  for (final repository in sortedRepositories) {
    if (!_matches(repository, needle)) continue;
    (pinned.contains(repository.ref)
            ? pinnedRepositories
            : byWorkspace.putIfAbsent(repository.workspaceName, () => []))
        .add(repository);
  }
  final workspaces = _sortedIgnoringCase(
    byWorkspace.entries,
    (workspace) => workspace.key,
  );

  return [
    if (pinnedRepositories.isNotEmpty) PinnedGroup(pinnedRepositories),
    for (final MapEntry(key: name, value: repositories) in workspaces)
      WorkspaceGroup(name, repositories),
  ];
}

bool _matches(Repository repository, String lowercaseNeedle) =>
    lowercaseNeedle.isEmpty ||
    repository.name.toLowerCase().contains(lowercaseNeedle) ||
    repository.ref.slug.toLowerCase().contains(lowercaseNeedle);

List<T> _sortedIgnoringCase<T>(Iterable<T> items, String Function(T) textOf) {
  final keyed = [for (final item in items) (textOf(item).toLowerCase(), item)]
    ..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, item) in keyed) item];
}
