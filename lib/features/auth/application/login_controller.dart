import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/auth/data/auth_data_providers.dart';
import 'package:bitpocket/features/auth/domain/bitbucket_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final AsyncNotifierProvider<LoginController, void> loginControllerProvider =
    AsyncNotifierProvider.autoDispose<LoginController, void>(
      LoginController.new,
    );

/// Signs in with email and API token: one request, then the session.
class LoginController extends AsyncNotifier<void> {
  static bool canSubmit(String email, String apiToken) =>
      email.trim().isNotEmpty && apiToken.trim().isNotEmpty;

  @override
  void build() {}

  Future<void> signIn({required String email, required String apiToken}) async {
    if (!canSubmit(email, apiToken) || state.isLoading) return;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () =>
          _signIn(Credentials(email: email.trim(), apiToken: apiToken.trim())),
    );
    if (ref.mounted) state = result;
  }

  Future<void> _signIn(Credentials credentials) async {
    final user = await ref.read(authRepositoryProvider).verify(credentials);
    final missing = BitbucketScope.missingFrom(user.grantedScopes);
    if (missing.isNotEmpty) {
      throw MissingScope([for (final scope in missing) scope.apiName]);
    }
    await ref
        .read(sessionProvider.notifier)
        .signIn(Session(account: user.account, credentials: credentials));
  }
}
