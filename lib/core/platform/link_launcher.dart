import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

abstract interface class LinkLauncher {
  Future<void> open(Uri uri);
}

class UrlLinkLauncher implements LinkLauncher {
  const new();

  @override
  Future<void> open(Uri uri) async {
    if (!uri.isScheme('https')) return;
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
