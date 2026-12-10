import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/features/repositories/data/bitbucket_workspace_repository.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/bitbucket_routes.dart';
import '../../support/fixtures.dart';
import '../../support/http_harness.dart';
import '../../support/json_paths.dart';

void main() {
  late HttpHarness harness;
  late BitbucketWorkspaceRepository repository;

  setUp(() {
    harness = HttpHarness();
    repository = BitbucketWorkspaceRepository(
      PageIterator(harness.coordinator),
    );
  });

  test('workspaces parses the memberships', () async {
    harness.adapter.onJson('GET', workspacesUrl, fixture('user_workspaces'));

    expect(await repository.workspaces(), const [
      Workspace(slug: 'acme'),
      Workspace(slug: 'globex'),
    ]);
  });

  test('repositories follows every page with trimmed fields', () async {
    harness.adapter
      ..onJson('GET', repositoriesUrl('acme'), fixture('repositories_acme'))
      ..onJson(
        'GET',
        repositoriesUrl('acme', page: 2),
        fixture('repositories_acme_page2'),
      );

    final repositories = await repository.repositories(
      const Workspace(slug: 'acme'),
    );

    expect(
      [for (final r in repositories) r.ref.fullName],
      ['acme/web-app', 'acme/api', 'acme/docs'],
    );
    expect(repositories.first.workspaceName, 'Acme');
    expect(harness.adapter.requests, hasLength(2));
  });

  test('a malformed full name is a Server failure', () async {
    harness.adapter.onJson('GET', repositoriesUrl('acme'), {
      'values': [
        {'name': 'Broken', 'full_name': 'no-slash'},
      ],
    });

    await expectLater(
      repository.repositories(const Workspace(slug: 'acme')),
      throwsA(isA<Server>()),
    );
  });

  for (final optional in ['values.workspace', 'values.workspace.name']) {
    test('without "$optional" a repository is filed under the workspace '
        'slug', () async {
      harness.adapter.onJson(
        'GET',
        repositoriesUrl('globex'),
        withoutKey(fixture('repositories_globex'), optional),
      );

      final repositories = await repository.repositories(
        const Workspace(slug: 'globex'),
      );

      expect(repositories.single.ref.fullName, 'globex/mobile');
      expect(repositories.single.workspaceName, 'globex');
    });
  }
}
