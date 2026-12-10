import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

abstract interface class AppInfo {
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
