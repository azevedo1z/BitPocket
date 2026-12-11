import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:bitpocket/features/inbox/domain/inbox.dart';
import 'package:bitpocket/features/inbox/domain/load_inbox.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/repositories/application/repositories_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final class InboxState {
  const new({required this.filter, required this.results});

  final InboxFilter filter;
  final Map<InboxFilter, AsyncValue<InboxSnapshot>> results;

  AsyncValue<InboxSnapshot> get current =>
      results[filter] ?? const AsyncLoading();

  Iterable<PullRequestSummary> get loadedItems => {
    for (final result in results.values)
      for (final item in result.value?.items ?? const <PullRequestSummary>[])
        item.key: item,
  }.values;

  InboxState copyWith({
    InboxFilter? filter,
    Map<InboxFilter, AsyncValue<InboxSnapshot>>? results,
  }) => InboxState(
    filter: filter ?? this.filter,
    results: results ?? this.results,
  );
}

final loadInboxProvider = Provider<LoadInbox>(
  (ref) => LoadInbox(ref.watch(pullRequestRepositoryProvider)),
);

final inboxControllerProvider = NotifierProvider<InboxController, InboxState>(
  InboxController.new,
);

class InboxController extends Notifier<InboxState> {
  final Map<InboxFilter, _Load> _loads = {};

  @override
  InboxState build() {
    ref
      ..onDispose(_cancelLoads)
      ..listen(pullRequestChangesProvider, (_, change) {
        if (change != null) _apply(change);
      });
    final signedIn = ref.watch(
      sessionProvider.select((session) => session.value != null),
    );
    const initial = InboxFilter.reviewing;
    if (signedIn) unawaited(Future.microtask(() => _load(initial)));
    return const InboxState(
      filter: initial,
      results: {initial: AsyncLoading()},
    );
  }

  void select(InboxFilter filter) {
    if (filter != state.filter) unawaited(markSeen());
    state = state.copyWith(filter: filter);
    if (!state.results.containsKey(filter)) unawaited(_load(filter));
  }

  Future<void> refresh() async {
    ref
      ..invalidate(repositoriesProvider)
      ..invalidate(buildStatusProvider);
    final hasList = state.current.value?.items.isNotEmpty ?? false;
    await _load(state.filter, keepShownUntilComplete: hasList);
    await markSeen();
  }

  Future<void> retryFailures() {
    final snapshot = state.current.value;
    if (snapshot == null ||
        snapshot.failures.isEmpty ||
        snapshot.failedWorkspaces.isNotEmpty) {
      return refresh();
    }
    return _load(
      state.filter,
      only: [...snapshot.pending, ...snapshot.failures.keys],
      previous: snapshot,
    );
  }

  Future<void> markSeen() =>
      ref.read(inboxLastSeenProvider.notifier).markSeen(state.loadedItems);

  Future<void> _load(
    InboxFilter filter, {
    bool keepShownUntilComplete = false,
    List<InboxSource>? only,
    InboxSnapshot? previous,
  }) async {
    final session = ref.read(sessionProvider).value;
    if (session == null) return;
    _loads.remove(filter)?.cancel();
    final load = _loads[filter] = _Load();
    bool isCurrent() => identical(_loads[filter], load);

    if (!keepShownUntilComplete && previous == null) {
      _set(filter, const AsyncLoading());
    }
    final List<InboxSource> sources;
    final bool pinnedOnly;
    final Map<String, ApiFailure> failedWorkspaces;
    try {
      final catalog = await ref.read(repositoriesProvider.future);
      if (!isCurrent()) return;
      final plan = inboxSources(
        filter,
        repositories: [for (final r in catalog.repositories) r.ref],
        pinned: ref.read(pinnedRepositoriesProvider),
      );
      sources = only ?? plan.sources;
      pinnedOnly = plan.pinnedOnly;
      failedWorkspaces = catalog.failedWorkspaces;
    } on Object catch (error, stackTrace) {
      if (isCurrent()) {
        _set(filter, AsyncError(error, stackTrace));
        _loads.remove(filter);
        load.finish();
      }
      return;
    }

    load.listen(
      ref.read(loadInboxProvider)(
        sources,
        userUuid: session.account.uuid,
        pinnedOnly: pinnedOnly,
        failedWorkspaces: failedWorkspaces,
        previous: previous,
      ),
      onSnapshot: (snapshot) {
        if (keepShownUntilComplete && !snapshot.isComplete) return;
        _set(filter, AsyncData(load.changes.fold(snapshot, _applied)));
      },
      onError: (error, stackTrace) =>
          _set(filter, AsyncError(error, stackTrace)),
      onDone: () {
        if (isCurrent()) _loads.remove(filter);
      },
    );
    await load.done;
  }

  void _apply(PullRequestChange change) {
    for (final load in _loads.values) {
      load.changes.add(change);
    }
    state = state.copyWith(
      results: {
        for (final MapEntry(key: filter, value: result)
            in state.results.entries)
          filter: result.whenData((snapshot) => _applied(snapshot, change)),
      },
    );
  }

  static InboxSnapshot _applied(
    InboxSnapshot snapshot,
    PullRequestChange change,
  ) => snapshot.applying(change);

  void _set(InboxFilter filter, AsyncValue<InboxSnapshot> value) {
    state = state.copyWith(results: {...state.results, filter: value});
  }

  void _cancelLoads() {
    for (final load in _loads.values) {
      load.cancel();
    }
    _loads.clear();
  }
}

final class _Load {
  final Completer<void> _done = Completer();
  StreamSubscription<InboxSnapshot>? _subscription;

  final List<PullRequestChange> changes = [];

  Future<void> get done => _done.future;

  void listen(
    Stream<InboxSnapshot> snapshots, {
    required void Function(InboxSnapshot snapshot) onSnapshot,
    required void Function(Object error, StackTrace stackTrace) onError,
    required void Function() onDone,
  }) {
    _subscription = snapshots.listen(
      onSnapshot,
      onError: onError,
      onDone: () {
        onDone();
        finish();
      },
    );
  }

  void finish() {
    if (!_done.isCompleted) _done.complete();
  }

  void cancel() {
    unawaited(_subscription?.cancel());
    finish();
  }
}

final inboxLastSeenProvider = NotifierProvider<InboxLastSeen, DateTime?>(
  InboxLastSeen.new,
);

class InboxLastSeen extends Notifier<DateTime?> {
  static const _preference = 'inbox.lastSeen';

  @override
  DateTime? build() {
    final uuid = ref.watch(
      sessionProvider.select((session) => session.value?.account.uuid),
    );
    if (uuid == null) return null;
    final stored = ref.read(preferencesStoreProvider).string(uuid, _preference);
    return stored == null ? null : DateTime.tryParse(stored);
  }

  Future<void> markSeen(Iterable<PullRequestSummary> onScreen) async {
    final latest = latestUpdate(onScreen);
    final current = state;
    final uuid = ref.read(sessionProvider).value?.account.uuid;
    if (uuid == null || latest == null) return;
    if (current != null && !latest.isAfter(current)) return;
    state = latest;
    await ref
        .read(preferencesStoreProvider)
        .setString(uuid, _preference, latest.toUtc().toIso8601String());
  }
}

final inboxNewCountProvider = Provider<int>(
  (ref) => countNew(
    ref.watch(inboxControllerProvider).loadedItems,
    ref.watch(inboxLastSeenProvider),
  ),
);
