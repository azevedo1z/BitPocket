import 'package:bitpocket/core/routing/app_routes.dart';

String? sessionRedirect({required bool? signedIn, required Uri location}) {
  final path = location.path;
  final atGate = path == SplashRoute.path || path == LoginRoute.path;
  final target = atGate
      ? _internalPath(location.queryParameters[returnLocationParameter])
      : location.toString();

  if (signedIn == null) {
    return path == SplashRoute.path ? null : SplashRoute(from: target).location;
  }
  if (!signedIn) {
    return path == LoginRoute.path ? null : LoginRoute(from: target).location;
  }
  return atGate ? target ?? InboxRoute.path : null;
}

String? _internalPath(String? value) =>
    value != null && value.startsWith('/') && !value.startsWith('//')
    ? value
    : null;
