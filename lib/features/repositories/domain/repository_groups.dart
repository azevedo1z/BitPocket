import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';

/// A titled section of the repository list.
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

/// Pinned repositories first, then one group per workspace, each sorted by
/// name; a pinned repository appears only once. [query] filters by name or
/// slug, ignoring case. Empty groups are left out.
List<RepositoryGroup> groupRepositories(
  List<Repository> repositories, {
  required Set<RepositoryRef> pinned,
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  final matching = [
    for (final repository in repositories)
      if (needle.isEmpty ||
          repository.name.toLowerCase().contains(needle) ||
          repository.ref.slug.toLowerCase().contains(needle))
        repository,
  ]..sort(_byName);

  final pinnedRepositories = [
    for (final repository in matching)
      if (pinned.contains(repository.ref)) repository,
  ];
  final byWorkspace = <String, List<Repository>>{};
  for (final repository in matching) {
    if (pinned.contains(repository.ref)) continue;
    byWorkspace.putIfAbsent(repository.workspaceName, () => []).add(repository);
  }
  final workspaceNames = byWorkspace.keys.toList()..sort(_compareIgnoringCase);

  return [
    if (pinnedRepositories.isNotEmpty) PinnedGroup(pinnedRepositories),
    for (final name in workspaceNames) WorkspaceGroup(name, byWorkspace[name]!),
  ];
}

int _byName(Repository a, Repository b) => _compareIgnoringCase(a.name, b.name);

int _compareIgnoringCase(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());
