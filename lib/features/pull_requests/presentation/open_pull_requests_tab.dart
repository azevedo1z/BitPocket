import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OpenPullRequestsTab extends ConsumerWidget {
  const new({required this.repository, super.key});

  final RepositoryRef repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = openPullRequestsProvider(repository);
    return AsyncValueView(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      isEmpty: (pullRequests) => pullRequests.isEmpty,
      empty: EmptyView(message: l10n.pullRequestsEmpty, icon: Icons.merge_type),
      data: (pullRequests) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future).settled,
        child: ListView.builder(
          // Pull-to-refresh must work even when the list fits the screen.
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: pullRequests.length,
          itemBuilder: (context, index) =>
              PullRequestTile(pullRequest: pullRequests[index]),
        ),
      ),
    );
  }
}

class PullRequestTile extends StatelessWidget {
  const new({required this.pullRequest, super.key});

  final PullRequestSummary pullRequest;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: () => unawaited(
      context.push(
        PullRequestRoute(pullRequest.repository, pullRequest.id).location,
      ),
    ),
    title: Text(pullRequest.title),
    subtitle: Text(
      AppLocalizations.of(context).pullRequestSubtitle(
        pullRequest.id,
        pullRequest.author.displayName,
        formatDateTime(context, pullRequest.updatedOn),
      ),
    ),
  );
}
