import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Open pull requests of a repository; loaded once per visit of its screen.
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

/// The user's latest action on a pull request (null before the first one).
/// Lists listen to it to follow the action without a reload.
final pullRequestChangesProvider =
    NotifierProvider<PullRequestChanges, PullRequestChange?>(
      PullRequestChanges.new,
    );

class PullRequestChanges extends Notifier<PullRequestChange?> {
  @override
  PullRequestChange? build() => null;

  /// Safe to call after the session ended: nobody is listening then.
  void publish(PullRequestChange change) {
    if (ref.mounted) state = change;
  }
}

/// The combined build status of one pull request. Requested when a row is
/// first built on screen, so rows never shown cost no request (DD07).
final FutureProviderFamily<BuildStatus, (RepositoryRef, int)>
buildStatusProvider = FutureProvider.autoDispose
    .family<BuildStatus, (RepositoryRef, int)>((ref, pullRequest) async {
      // Kept, even while in flight, until the next refresh invalidates the
      // family: a row that scrolls out and back must not spend another
      // request (D3). A failure is not kept, so the row asks again.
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
