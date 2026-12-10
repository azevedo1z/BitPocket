import 'app_harness.dart';
import 'bitbucket_routes.dart';
import 'fake_bitbucket_adapter.dart';
import 'fixtures.dart';

/// The sample account's repositories (fixtures): two workspaces, four
/// repositories, `acme` spread over two pages.
const sampleRepositories = [
  'acme/web-app',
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

/// Answers the Inbox's Reviewing query of every sample repository: the
/// given payload, or no pull requests.
void serveReviewing(
  FakeBitbucketAdapter adapter, [
  Map<String, Object> payloads = const {},
]) {
  for (final repository in sampleRepositories) {
    adapter.onJson(
      'GET',
      reviewingUrl(repository, testAccount.uuid),
      payloads[repository] ?? {'values': <Object>[]},
    );
  }
}

/// The sample account with nothing waiting in the Inbox.
void serveSampleAccount(FakeBitbucketAdapter adapter) {
  serveSampleRepositories(adapter);
  serveReviewing(adapter);
}
