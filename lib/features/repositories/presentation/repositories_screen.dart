import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/features/repositories/application/repositories_providers.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:bitpocket/features/repositories/domain/repository_groups.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class RepositoriesScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<RepositoriesScreen> createState() => _RepositoriesScreenState();
}

class _RepositoriesScreenState extends ConsumerState<RepositoriesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repositories = ref.watch(repositoriesProvider);
    final pinned = ref.watch(pinnedRepositoriesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navRepositories)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchBar(
              hintText: l10n.searchRepositories,
              leading: const Icon(Icons.search),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: AsyncValueView(
              value: repositories,
              onRetry: () => ref.invalidate(repositoriesProvider),
              isEmpty: (catalog) =>
                  catalog.repositories.isEmpty &&
                  catalog.failedWorkspaces.isEmpty,
              empty: EmptyView(
                message: l10n.repositoriesEmpty,
                icon: Icons.folder_off_outlined,
              ),
              data: (catalog) => _RepositoryList(
                groups: groupRepositories(
                  catalog.repositories,
                  pinned: pinned,
                  query: _query,
                ),
                failedWorkspaces: catalog.failedWorkspaces.keys.toList(),
                pinned: pinned,
                query: _query,
                onRefresh: () =>
                    ref.refresh(repositoriesProvider.future).settled,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RepositoryList extends ConsumerWidget {
  const new({
    required this.groups,
    required this.failedWorkspaces,
    required this.pinned,
    required this.query,
    required this.onRefresh,
  });

  final List<RepositoryGroup> groups;
  final List<String> failedWorkspaces;
  final Set<RepositoryRef> pinned;
  final String query;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (groups.isEmpty && failedWorkspaces.isEmpty) {
      return EmptyView(
        message: l10n.repositoriesNoMatch(query.trim()),
        icon: Icons.search_off,
      );
    }
    // Flattened so only the rows on screen are built, however many
    // repositories the account has.
    final rows = <Widget Function()>[
      if (failedWorkspaces.isNotEmpty)
        () => NoticeCard(
          l10n.loadFailures(failedWorkspaces.join(', ')),
          action: TextButton(
            onPressed: () => unawaited(onRefresh()),
            child: Text(l10n.retry),
          ),
        ),
      for (final group in groups) ...[
        () => _SectionHeader(switch (group) {
          PinnedGroup() => l10n.pinnedRepositories,
          WorkspaceGroup(:final workspaceName) => workspaceName,
        }),
        for (final repository in group.repositories)
          () => _RepositoryTile(
            repository: repository,
            isPinned: pinned.contains(repository.ref),
          ),
      ],
    ];
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        // Pull-to-refresh must work even when the list fits the screen.
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: rows.length,
        itemBuilder: (context, index) => rows[index](),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const new(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _RepositoryTile extends ConsumerWidget {
  const new({required this.repository, required this.isPinned});

  final Repository repository;
  final bool isPinned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      title: Text(repository.name),
      subtitle: Text(repository.ref.fullName),
      onTap: () => context.go(RepoRoute(repository.ref).location),
      trailing: IconButton(
        tooltip: isPinned ? l10n.unpinRepository : l10n.pinRepository,
        icon: Icon(isPinned ? Icons.push_pin : Icons.push_pin_outlined),
        onPressed: () => unawaited(
          ref.read(pinnedRepositoriesProvider.notifier).toggle(repository.ref),
        ),
      ),
    );
  }
}
