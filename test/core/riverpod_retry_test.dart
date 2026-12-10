import 'package:bitpocket/app/app.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_bitbucket_adapter.dart';
import '../support/http_harness.dart';

void main() {
  test(
    'a failed provider makes exactly one request (retry disabled)',
    () async {
      final harness = HttpHarness();
      harness.adapter.on('GET', 'user', (_) => FakeResponse.empty(500));
      final failing = FutureProvider<Object>(
        (ref) => harness.coordinator.getJson('user'),
      );
      final container = ProviderContainer.test(retry: noRetry)
        ..listen(failing, (_, _) {});

      await expectLater(container.read(failing.future), throwsA(isA<Server>()));
      // Riverpod's first automatic retry would come after 200 ms.
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(harness.adapter.countOf('GET', 'user'), 1);
    },
  );
}
