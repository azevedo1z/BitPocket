import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/core/widgets/pixel_art.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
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
              leading: const Icon(Icons.search_rounded),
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
                artwork: PixelArtwork.folder,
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
        artwork: PixelArtwork.magnifier,
      );
    }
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
        () => SectionHeader(switch (group) {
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
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: rows.length,
        itemBuilder: (context, index) => rows[index](),
      ),
    );
  }
}

class _RepositoryTile extends ConsumerWidget {
  const new({required this.repository, required this.isPinned});

  final Repository repository;
  final bool isPinned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: Avatar(name: repository.name, image: repository.avatar),
      title: Text(repository.name),
      onTap: () => context.go(RepoRoute(repository.ref).location),
      trailing: IconButton(
        tooltip: isPinned ? l10n.unpinRepository : l10n.pinRepository,
        icon: Icon(isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined),
        onPressed: () => unawaited(
          ref.read(pinnedRepositoriesProvider.notifier).toggle(repository.ref),
        ),
      ),
    );
  }
}
