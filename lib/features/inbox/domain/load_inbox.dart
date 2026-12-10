import 'dart:async';

import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/inbox/domain/inbox.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

/// Runs the Inbox queries in parallel and reports a snapshot each time one
/// finishes, so results show as they arrive and failures stay per source.
class LoadInbox {
  const new(this._pullRequests);

  final PullRequestRepository _pullRequests;

  /// Loads [sources] for [userUuid], merging into [previous] (a retry keeps
  /// what already loaded). Every query is started at once; the request
  /// coordinator caps how many run.
  Stream<InboxSnapshot> call(
    List<InboxSource> sources, {
    required String userUuid,
    required bool pinnedOnly,
    Map<String, ApiFailure> failedWorkspaces = const {},
    InboxSnapshot? previous,
  }) {
    final items = {
      for (final item in previous?.items ?? const <PullRequestSummary>[])
        item.key: item,
    };
    final failures = {...?previous?.failures}
      ..removeWhere((source, _) => sources.contains(source));
    final pending = {...sources};
    final controller = StreamController<InboxSnapshot>();

    InboxSnapshot snapshot() => InboxSnapshot(
      items: items.values.toList()
        ..sort((a, b) => b.updatedOn.compareTo(a.updatedOn)),
      pending: {...pending},
      failures: {...failures},
      pinnedOnly: pinnedOnly,
      failedWorkspaces: failedWorkspaces,
    );

    controller.add(snapshot());
    if (sources.isEmpty) {
      unawaited(controller.close());
      return controller.stream;
    }
    for (final source in sources) {
      unawaited(
        _query(source, userUuid)
            .then(
              (found) {
                for (final item in found) {
                  items[item.key] = item;
                }
              },
              onError: (Object error) {
                failures[source] = error is ApiFailure ? error : const Server();
              },
            )
            .whenComplete(() {
              pending.remove(source);
              if (controller.isClosed) return;
              controller.add(snapshot());
              if (pending.isEmpty) unawaited(controller.close());
            }),
      );
    }
    return controller.stream;
  }

  Future<List<PullRequestSummary>> _query(InboxSource source, String user) =>
      switch (source) {
        ReviewingIn(:final repository) => _pullRequests.reviewing(
          repository,
          userUuid: user,
        ),
        AuthoredIn(:final workspace) => _pullRequests.authoredBy(
          workspace,
          userUuid: user,
        ),
      };
}
