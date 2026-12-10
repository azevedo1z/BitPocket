import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/auth/data/bitbucket_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/http_harness.dart';

void main() {
  late HttpHarness harness;
  late BitbucketAuthRepository repository;

  setUp(() {
    harness = HttpHarness();
    repository = BitbucketAuthRepository(
      (_) => harness.coordinator,
      () => harness.coordinator,
    );
  });

  test('verify returns the account and the granted scopes', () async {
    harness.adapter.on(
      'GET',
      'user',
      (_) => FakeResponse.json(
        fixture('user'),
        headers: {
          'x-oauth-scopes': 'read:user:bitbucket, write:pullrequest:bitbucket',
        },
      ),
    );

    final user = await repository.verify(testCredentials);

    expect(user.account.uuid, '{11111111-1111-4111-8111-111111111111}');
    expect(user.account.displayName, 'Test Reviewer');
    expect(user.grantedScopes, {
      'read:user:bitbucket',
      'write:pullrequest:bitbucket',
    });
    expect(harness.adapter.requests, hasLength(1));
  });

  test('verify reports an unknown grant when the header is absent', () async {
    harness.adapter.onJson('GET', 'user', fixture('user'));

    final user = await repository.verify(testCredentials);

    expect(user.grantedScopes, isNull);
  });

  test('verify passes wrong credentials through as Unauthorized', () async {
    harness.adapter.on('GET', 'user', (_) => FakeResponse.empty(401));

    await expectLater(
      repository.verify(testCredentials),
      throwsA(isA<Unauthorized>()),
    );
  });

  test('the signed-in avatar is the picture of the account', () async {
    harness.adapter.onJson('GET', accountAvatarUrl, {
      'links': {
        'avatar': {'href': 'https://avatars.example.com/reviewer.png'},
      },
    });

    expect(
      await repository.signedInAvatar(),
      Uri.parse('https://avatars.example.com/reviewer.png'),
    );
  });

  test('an account without a picture has no avatar', () async {
    harness.adapter.onJson('GET', accountAvatarUrl, fixture('user'));

    expect(await repository.signedInAvatar(), isNull);
  });

  test('verify maps a user payload it cannot read to Server', () async {
    harness.adapter.onJson('GET', 'user', {'uuid': 42});

    await expectLater(
      repository.verify(testCredentials),
      throwsA(isA<Server>()),
    );
  });
}
