import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:bitpocket/features/repositories/data/repositories_data_providers.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:bitpocket/features/repositories/domain/workspace_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Every repository of every workspace, workspaces loaded in parallel
/// (bounded by the coordinator's cap). Kept while signed in and reloaded
/// only on pull-to-refresh, so the Inbox and the list share one load (D3).
///
/// A workspace whose listing fails is reported in the catalog; only a
/// failure to list the workspaces themselves fails the whole provider.
final repositoriesProvider = FutureProvider<RepositoryCatalog>((ref) async {
  final source = ref.watch(workspaceRepositoryProvider);
  final workspaces = await source.workspaces();
  final listings = await Future.wait([
    for (final workspace in workspaces) _list(source, workspace),
  ]);
  return RepositoryCatalog(
    repositories: [for (final listing in listings) ...listing.repositories],
    failedWorkspaces: {
      for (final (index, listing) in listings.indexed)
        workspaces[index].slug: ?listing.failure,
    },
  );
});

typedef _Listing = ({List<Repository> repositories, ApiFailure? failure});

Future<_Listing> _list(WorkspaceRepository source, Workspace workspace) async {
  try {
    return (repositories: await source.repositories(workspace), failure: null);
  } on ApiFailure catch (failure) {
    return (repositories: const <Repository>[], failure: failure);
  }
}

/// Pinned repositories of the signed-in account (persisted, DD11).
final pinnedRepositoriesProvider =
    NotifierProvider<PinnedRepositories, Set<RepositoryRef>>(
      PinnedRepositories.new,
    );

class PinnedRepositories extends Notifier<Set<RepositoryRef>> {
  static const _preference = 'pins';

  String? get _accountUuid => ref.read(sessionProvider).value?.account.uuid;

  @override
  Set<RepositoryRef> build() {
    final uuid = ref.watch(
      sessionProvider.select((session) => session.value?.account.uuid),
    );
    if (uuid == null) return const {};
    return {
      for (final name
          in ref.read(preferencesStoreProvider).stringList(uuid, _preference))
        ?RepositoryRef.tryParse(name),
    };
  }

  Future<void> toggle(RepositoryRef repository) async {
    final uuid = _accountUuid;
    if (uuid == null) return;
    final next = {...state};
    if (!next.remove(repository)) next.add(repository);
    state = next;
    await ref
        .read(preferencesStoreProvider)
        .setStringList(
          uuid,
          _preference,
          [for (final pinned in next) pinned.fullName]..sort(),
        );
  }
}
