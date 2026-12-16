import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/back_arrow.dart';
import 'package:bitpocket/core/widgets/inline_state.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
import 'package:bitpocket/features/commits/application/commits_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_file_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class CommitScreen extends ConsumerWidget {
  const new({required this.route, super.key});

  final CommitRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = commitProvider((route.repository, route.hash));
    return Scaffold(
      appBar: AppBar(
        leading: BackArrow(parent: RepoRoute(route.repository)),
        title: Text(l10n.commitTitle(shortHashOf(route.hash))),
      ),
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
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.screenEdge,
              vertical: Spacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(commit.message.trim()),
                const SizedBox(height: Spacing.sm),
                DefaultTextStyle.merge(
                  style: theme.textTheme.bodySmall,
                  child: MetaLine([
                    Text(commit.author),
                    Text(formatDateTime(context, commit.date)),
                  ]),
                ),
                SectionHeader(l10n.commitChangedFiles, inset: false),
              ],
            ),
          ),
        ),
        ...switch (files) {
          AsyncValue(isLoading: true) => const [
            SliverToBoxAdapter(child: InlineLoading()),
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
              child: InlineError(
                error: error,
                onRetry: () => ref.invalidate(diffstatProvider(source)),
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
