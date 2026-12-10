import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

final FutureProviderFamily<List<PullRequestSummary>, RepositoryRef>
openPullRequestsProvider = FutureProvider.autoDispose
    .family<List<PullRequestSummary>, RepositoryRef>((ref, repository) {
      ref.listen(pullRequestChangesProvider, (_, change) {
        final closedHere =
            change is PullRequestClosed && change.repository == repository;
        if (closedHere) ref.invalidateSelf();
      });
      return ref
          .watch(pullRequestRepositoryProvider)
          .openPullRequests(repository);
    });

final pullRequestChangesProvider =
    NotifierProvider<PullRequestChanges, PullRequestChange?>(
      PullRequestChanges.new,
    );

class PullRequestChanges extends Notifier<PullRequestChange?> {
  @override
  PullRequestChange? build() => null;

  void publish(PullRequestChange change) {
    if (ref.mounted) state = change;
  }
}

final FutureProviderFamily<BuildStatus, (RepositoryRef, int)>
buildStatusProvider = FutureProvider.autoDispose
    .family<BuildStatus, (RepositoryRef, int)>((ref, pullRequest) async {
      final kept = ref.keepAlive();
      try {
        return await ref
            .watch(pullRequestRepositoryProvider)
            .buildStatus(pullRequest.$1, pullRequest.$2);
      } on Object {
        kept.close();
        rethrow;
      }
    });

final FutureProviderFamily<List<BuildCheck>, (RepositoryRef, int)>
buildChecksProvider = FutureProvider.autoDispose
    .family<List<BuildCheck>, (RepositoryRef, int)>(
      (ref, pullRequest) => ref
          .watch(pullRequestRepositoryProvider)
          .buildChecks(pullRequest.$1, pullRequest.$2),
    );
