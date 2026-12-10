import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/features/commits/application/commits_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The branches of a repository, the most recently changed first. The
/// search is answered by Bitbucket (a repository can have more branches
/// than one page), once typing pauses.
class BranchesTab extends ConsumerStatefulWidget {
  const new({required this.repository, super.key});

  final RepositoryRef repository;

  @override
  ConsumerState<BranchesTab> createState() => _BranchesTabState();
}

class _BranchesTabState extends ConsumerState<BranchesTab> {
  /// Long enough that a word typed at normal speed costs one request (D3).
  static const _typingPause = Duration(milliseconds: 400);

  String _query = '';
  Timer? _pause;

  void _search(String text) {
    _pause?.cancel();
    _pause = Timer(_typingPause, () => setState(() => _query = text.trim()));
  }

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = branchesProvider((widget.repository, _query));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SearchBar(
            hintText: l10n.searchBranches,
            leading: const Icon(Icons.search),
            onChanged: _search,
          ),
        ),
        Expanded(
          child: AsyncValueView(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            isEmpty: (branches) => branches.isEmpty,
            empty: EmptyView(
              message: _query.isEmpty
                  ? l10n.branchesEmpty
                  : l10n.branchesNoMatch(_query),
              icon: Icons.account_tree_outlined,
            ),
            data: (branches) => RefreshIndicator(
              onRefresh: () => ref.refresh(provider.future).settled,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: branches.length,
                itemBuilder: (context, index) => _BranchTile(
                  repository: widget.repository,
                  branch: branches[index],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BranchTile extends StatelessWidget {
  const new({required this.repository, required this.branch});

  final RepositoryRef repository;
  final Branch branch;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(branch.name),
    subtitle: Text(
      AppLocalizations.of(context).branchByline(
        branch.head.author,
        formatDateTime(context, branch.head.date),
      ),
    ),
    trailing: const Icon(Icons.chevron_right),
    // Its history is the Commits tab, filtered.
    onTap: () => context.go(
      RepoRoute(repository, tab: RepoTab.commits, branch: branch.name).location,
    ),
  );
}
