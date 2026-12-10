import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/features/commits/application/commits_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A commit: its message and what it changed, with the pull request diff's
/// file sections, read-only.
class CommitScreen extends ConsumerWidget {
  const new({required this.route, super.key});

  final CommitRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = commitProvider((route.repository, route.hash));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.commitTitle(abbreviate(route.hash)))),
      body: AsyncValueView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (commit) => _CommitBody(
          commit,
          DiffSource.commit(route.repository, route.hash),
        ),
      ),
    );
  }
}

class _CommitBody extends ConsumerWidget {
  const new(this.commit, this.source);

  final Commit commit;
  final DiffSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final files = ref.watch(diffstatProvider(source));
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(commit.message.trim()),
                const SizedBox(height: 8),
                Text(
                  l10n.branchByline(
                    commit.author,
                    formatDateTime(context, commit.date),
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.commitChangedFiles,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
        ...switch (files) {
          AsyncValue(isLoading: true) => const [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              ),
            ),
          ],
          AsyncData(value: []) => [
            SliverToBoxAdapter(child: ListTile(title: Text(l10n.diffEmpty))),
          ],
          AsyncData(:final value) => [
            for (final file in value)
              DiffFileSection(
                key: ValueKey(file.path),
                source: source,
                file: file,
              ),
          ],
          AsyncError(:final error) => [
            SliverToBoxAdapter(
              child: ListTile(
                title: Text(failureMessage(l10n, error, now: DateTime.now())),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(diffstatProvider(source)),
                  child: Text(l10n.retry),
                ),
              ),
            ),
          ],
          _ => const <Widget>[],
        },
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
        ),
      ],
    );
  }
}
