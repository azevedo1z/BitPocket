import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? locationFor(String url) =>
      routeForBitbucketUrl(Uri.parse(url))?.location;

  group('a bitbucket.org address opens the matching screen:', () {
    const cases = {
      'https://bitbucket.org/acme/web-app/pull-requests/42':
          '/repos/acme/web-app/pull-requests/42',
      'https://bitbucket.org/acme/web-app/pull-requests/42/':
          '/repos/acme/web-app/pull-requests/42',
      'https://bitbucket.org/acme/web-app/pull-requests/42/overview':
          '/repos/acme/web-app/pull-requests/42',
      'https://bitbucket.org/acme/web-app/pull-requests/42/add-retry-button':
          '/repos/acme/web-app/pull-requests/42',
      'https://bitbucket.org/acme/web-app/pull-requests/42#comment-7':
          '/repos/acme/web-app/pull-requests/42',
      'https://bitbucket.org/acme/web-app/pull-requests/42/diff':
          '/repos/acme/web-app/pull-requests/42/diff',
      'https://www.bitbucket.org/acme/web-app/pull-requests/42':
          '/repos/acme/web-app/pull-requests/42',
      'https://bitbucket.org/acme/web-app': '/repos/acme/web-app',
      'https://bitbucket.org/acme/web-app/': '/repos/acme/web-app',
      'https://bitbucket.org/acme/web-app/pull-requests': '/repos/acme/web-app',
      'https://bitbucket.org/acme/web-app/commits':
          '/repos/acme/web-app?tab=commits',
      'https://bitbucket.org/acme/web-app/commits/0123abc':
          '/repos/acme/web-app/commits/0123abc',
      'https://bitbucket.org/acme/web-app/commits/branch/feature/login':
          '/repos/acme/web-app?tab=commits&branch=feature%2Flogin',
      'https://bitbucket.org/acme/web-app/branches':
          '/repos/acme/web-app?tab=branches',
      'https://bitbucket.org/acme/web-app/pipelines/results/120':
          '/repos/acme/web-app?tab=pipelines',
    };

    for (final MapEntry(key: url, value: location) in cases.entries) {
      test(url, () => expect(locationFor(url), location));
    }
  });

  group('an address the app has no screen for is left to the browser:', () {
    const urls = [
      'https://bitbucket.org/acme/web-app/src/main/README.md',
      'https://bitbucket.org/acme/web-app/pull-requests/new',
      'https://bitbucket.org/acme/web-app/commits/not-a-hash',
      'https://bitbucket.org/acme',
      'https://bitbucket.org/',
      'https://bitbucket.org/account/settings',
      'https://bitbucket.org/dashboard/overview',
      'https://bitbucket.org/workspaces/acme',
      'https://example.com/acme/web-app/pull-requests/42',
      'https://bitbucket.org.example.com/acme/web-app/pull-requests/42',
      'https://notbitbucket.org/acme/web-app/pull-requests/42',
      'http://bitbucket.org/acme/web-app/pull-requests/42',
    ];

    for (final url in urls) {
      test(url, () => expect(locationFor(url), isNull));
    }
  });
}
