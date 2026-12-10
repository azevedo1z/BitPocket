import 'package:bitpocket/core/routing/app_routes.dart';

/// Where the router must go for the session state, or null to stay.
/// [signedIn] is null while the stored session is still being read, so a
/// cold-start target (e.g. a deep link) is kept until it is known (D-6).
String? sessionRedirect({required bool? signedIn, required Uri location}) {
  final path = location.path;
  final atGate = path == SplashRoute.path || path == LoginRoute.path;
  final target = atGate
      ? _internalPath(location.queryParameters[fromParameter])
      : location.toString();

  if (signedIn == null) {
    return path == SplashRoute.path ? null : SplashRoute(from: target).location;
  }
  if (!signedIn) {
    return path == LoginRoute.path ? null : LoginRoute(from: target).location;
  }
  return atGate ? target ?? InboxRoute.path : null;
}

/// Accepts only app paths, so `from` cannot send the user elsewhere.
String? _internalPath(String? value) =>
    value != null && value.startsWith('/') && !value.startsWith('//')
    ? value
    : null;
