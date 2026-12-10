import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens links outside the app (browser, Jira app), behind an interface so
/// screens stay testable and platform-neutral (P3).
abstract interface class LinkLauncher {
  Future<void> open(Uri uri);
}

class UrlLinkLauncher implements LinkLauncher {
  const new();

  @override
  Future<void> open(Uri uri) async {
    // Links come from API content: only web links leave the app.
    if (!uri.isScheme('https')) return;
    // BitPocket can be the phone's handler for bitbucket.org links: sent
    // out as usual, such a page would come straight back. A browser tab
    // inside the app cannot. Anything else may open in its own app (Jira).
    final isBitbucketPage = uri.host.toLowerCase().endsWith('bitbucket.org');
    await launchUrl(
      uri,
      mode: isBitbucketPage
          ? LaunchMode.inAppBrowserView
          : LaunchMode.externalApplication,
    );
  }
}

final linkLauncherProvider = Provider<LinkLauncher>(
  (ref) => const UrlLinkLauncher(),
);
