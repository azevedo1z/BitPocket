import 'package:bitpocket/core/domain/bitbucket_site.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

bool canOpenLink(Uri uri) => uri.isScheme('https');

abstract interface class LinkLauncher {
  Future<void> open(Uri uri);
}

class UrlLinkLauncher implements LinkLauncher {
  const new();

  @override
  Future<void> open(Uri uri) async {
    if (!canOpenLink(uri)) return;
    await launchUrl(
      uri,
      mode: isBitbucketHost(uri.host)
          ? LaunchMode.inAppBrowserView
          : LaunchMode.externalApplication,
    );
  }
}

final linkLauncherProvider = Provider<LinkLauncher>(
  (ref) => const UrlLinkLauncher(),
);
