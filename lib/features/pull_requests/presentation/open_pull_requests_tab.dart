import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_row_status.dart';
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
      empty: EmptyView(message: l10n.pullRequestsEmpty),
      data: (pullRequests) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future).settled,
        child: ListView.builder(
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
    leading: Avatar(
      name: pullRequest.author.displayName,
      image: pullRequest.author.avatar,
    ),
    title: Text(pullRequest.title),
    trailing: PullRequestReviews(pullRequest),
    subtitle: MetaLine([
      IdText(AppLocalizations.of(context).pullRequestNumber(pullRequest.id)),
      Text(pullRequest.author.displayName),
      Text(formatRelativeTime(context, pullRequest.updatedOn)),
    ]),
  );
}
