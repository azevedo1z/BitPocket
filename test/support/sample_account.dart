import 'package:bitpocket/core/domain/repository_ref.dart';

import 'app_harness.dart';
import 'bitbucket_routes.dart';
import 'fake_bitbucket_adapter.dart';
import 'fixtures.dart';

const Map<String, Object> emptyPage = {'values': <Object>[]};

const webAppFullName = 'acme/web-app';
const webApp = RepositoryRef(workspace: 'acme', slug: 'web-app');

const List<String> sampleRepositories = [
  webAppFullName,
  'acme/api',
  'acme/docs',
  'globex/mobile',
];

void serveSampleRepositories(FakeBitbucketAdapter adapter) => adapter
  ..onJson('GET', workspacesUrl, fixture('user_workspaces'))
  ..onJson('GET', repositoriesUrl('acme'), fixture('repositories_acme'))
  ..onJson(
    'GET',
    repositoriesUrl('acme', page: 2),
    fixture('repositories_acme_page2'),
  )
  ..onJson('GET', repositoriesUrl('globex'), fixture('repositories_globex'));

void serveReviewing(
  FakeBitbucketAdapter adapter, [
  Map<String, Object> payloads = const {},
]) {
  for (final repository in sampleRepositories) {
    adapter.onJson(
      'GET',
      reviewingUrl(repository, testAccount.uuid),
      payloads[repository] ?? emptyPage,
    );
  }
}

void serveSampleAccount(FakeBitbucketAdapter adapter) {
  serveSampleRepositories(adapter);
  serveReviewing(adapter);
}
