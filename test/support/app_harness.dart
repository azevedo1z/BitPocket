import 'package:bitpocket/app/app.dart';
import 'package:bitpocket/app/app_router.dart';
import 'package:bitpocket/core/auth/account.dart';
import 'package:bitpocket/core/auth/secure_credential_store.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:bitpocket/core/platform/app_info.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/platform/text_file_sharer.dart';
import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bitbucket_routes.dart';
import 'fake_bitbucket_adapter.dart';
import 'http_harness.dart';

const testAccount = Account(
  uuid: '{11111111-1111-4111-8111-111111111111}',
  displayName: 'Test Reviewer',
);

const testSession = Session(account: testAccount, credentials: testCredentials);

/// Every scope BitPocket asks for, as the API reports them.
const allScopesHeader =
    'read:user:bitbucket, read:workspace:bitbucket, '
    'read:repository:bitbucket, read:pullrequest:bitbucket, '
    'write:pullrequest:bitbucket, read:pipeline:bitbucket';

/// An account without workspaces: the Inbox and lists load empty.
void serveNoWorkspaces(FakeBitbucketAdapter adapter) =>
    adapter.onJson('GET', workspacesUrl, {'values': <Object>[]});

final class RecordingLinkLauncher implements LinkLauncher {
  final List<Uri> opened = [];

  @override
  Future<void> open(Uri uri) async => opened.add(uri);
}

/// Lets [duration] pass, frame by frame, without waiting for animations to
/// end (a progress bar never does while a request is held).
Future<void> pumpFor(
  WidgetTester tester, [
  Duration duration = const Duration(seconds: 1),
]) async {
  const frame = Duration(milliseconds: 100);
  for (var elapsed = Duration.zero; elapsed < duration; elapsed += frame) {
    await tester.pump(frame);
  }
}

final class RecordingTextFileSharer implements TextFileSharer {
  /// File name and text of each share.
  final List<({String fileName, String text})> shared = [];

  @override
  Future<void> share({required String fileName, required String text}) async =>
      shared.add((fileName: fileName, text: text));
}

final class FixedAppInfo implements AppInfo {
  const new();

  @override
  Future<String> version() async => '1.2.0 (7)';
}

/// The whole app on a fake API, with in-memory secure storage and
/// preferences.
final class AppHarness {
  new _(this.tester, this.adapter, this.links, this.preferences);

  final RecordingTextFileSharer shares = RecordingTextFileSharer();

  final WidgetTester tester;
  final FakeBitbucketAdapter adapter;
  final RecordingLinkLauncher links;
  final SharedPreferences preferences;

  static Future<AppHarness> pump(
    WidgetTester tester, {
    Session? storedSession,
    Map<String, Object> preferences = const {},
    Locale locale = const Locale('en'),
    void Function(FakeBitbucketAdapter adapter) serve = serveNoWorkspaces,
    List<Override> overrides = const [],
    bool settle = true,
  }) async {
    FlutterSecureStorage.setMockInitialValues({});
    if (storedSession != null) {
      await SecureCredentialStore(
        const FlutterSecureStorage(),
        AppLogger(),
      ).save(storedSession);
    }
    SharedPreferences.setMockInitialValues(preferences);
    final loadedPreferences = await SharedPreferences.getInstance();
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final harness = AppHarness._(
      tester,
      FakeBitbucketAdapter(),
      RecordingLinkLauncher(),
      loadedPreferences,
    );
    addTearDown(() => expect(harness.adapter.unmatched, isEmpty));
    serve(harness.adapter);
    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(loadedPreferences),
          httpClientAdapterProvider.overrideWithValue(harness.adapter),
          linkLauncherProvider.overrideWithValue(harness.links),
          textFileSharerProvider.overrideWithValue(harness.shares),
          appInfoProvider.overrideWithValue(const FixedAppInfo()),
          ...overrides,
        ],
        child: const BitPocketApp(),
      ),
    );
    // A test that holds a request keeps a progress bar spinning: it cannot
    // settle, so it advances time instead.
    await (settle ? tester.pumpAndSettle() : pumpFor(tester));
    return harness;
  }

  ProviderContainer get container =>
      ProviderScope.containerOf(tester.element(find.byType(BitPocketApp)));

  Future<void> go(String location) async {
    container.read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }

  String get location => container
      .read(routerProvider)
      .routerDelegate
      .currentConfiguration
      .uri
      .toString();

  Future<Session?> storedSession() =>
      SecureCredentialStore(const FlutterSecureStorage(), AppLogger()).read();

  Future<String?> rememberedEmail() => SecureCredentialStore(
    const FlutterSecureStorage(),
    AppLogger(),
  ).rememberedEmail();
}
