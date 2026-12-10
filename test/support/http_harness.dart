import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/http/bitbucket_dio.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_bitbucket_adapter.dart';

const testCredentials = Credentials(
  email: 'reviewer@example.com',
  apiToken: 'test-token-not-real',
);

/// A coordinator wired to a [FakeBitbucketAdapter] and a controllable clock.
final class HttpHarness {
  factory({int maxConcurrentRequests = 4}) {
    final adapter = FakeBitbucketAdapter();
    addTearDown(() => expect(adapter.unmatched, isEmpty));
    final logger = AppLogger();
    final clock = TestClock();
    final coordinator = RequestCoordinator(
      createBitbucketDio(
        credentials: testCredentials,
        logger: logger,
        httpClientAdapter: adapter,
      ),
      clock: () => clock.now,
      maxConcurrentRequests: maxConcurrentRequests,
    );
    return HttpHarness._(coordinator, adapter, logger, clock);
  }

  new _(this.coordinator, this.adapter, this.logger, this.clock);

  final RequestCoordinator coordinator;
  final FakeBitbucketAdapter adapter;
  final AppLogger logger;
  final TestClock clock;
}

final class TestClock {
  DateTime now = DateTime.utc(2026, 12, 5, 12);

  void advance(Duration duration) => now = now.add(duration);
}
