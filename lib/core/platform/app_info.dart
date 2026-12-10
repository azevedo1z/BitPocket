import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// What the installed app knows about itself, behind an interface so
/// screens stay testable and platform-neutral (P3).
abstract interface class AppInfo {
  /// The version name with its build number, as `1.2.0 (7)`.
  Future<String> version();
}

class PackageAppInfo implements AppInfo {
  const new();

  @override
  Future<String> version() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  }
}

final appInfoProvider = Provider<AppInfo>((ref) => const PackageAppInfo());

final appVersionProvider = FutureProvider<String>(
  (ref) => ref.watch(appInfoProvider).version(),
);
