import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/http/bitbucket_dio.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/core/logging/logging_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The transport under `Dio`; null means the platform default. Tests
/// override it with a fake.
final httpClientAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

final coordinatorFactoryProvider = Provider<CoordinatorFactory>((ref) {
  final logger = ref.watch(appLoggerProvider);
  final adapter = ref.watch(httpClientAdapterProvider);
  return (credentials) => RequestCoordinator(
    createBitbucketDio(
      credentials: credentials,
      logger: logger,
      httpClientAdapter: adapter,
    ),
  );
});

/// The signed-in account's coordinator. Rebuilt per account; disposing it
/// (logout, 401) cancels everything in flight (D-1).
final requestCoordinatorProvider = Provider<RequestCoordinator>((ref) {
  final credentials = ref.watch(
    sessionProvider.select((session) => session.value?.credentials),
  );
  if (credentials == null) throw StateError('No signed-in account');
  final coordinator = ref.watch(coordinatorFactoryProvider)(credentials);
  final unauthorized = coordinator.unauthorized.listen(
    (_) => unawaited(ref.read(sessionProvider.notifier).expire()),
  );
  ref.onDispose(() {
    unawaited(unauthorized.cancel());
    coordinator.dispose();
  });
  return coordinator;
});

final pageIteratorProvider = Provider<PageIterator>(
  (ref) => PageIterator(ref.watch(requestCoordinatorProvider)),
);
