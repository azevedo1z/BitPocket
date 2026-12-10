import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/features/auth/application/login_controller.dart';
import 'package:bitpocket/features/auth/domain/bitbucket_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Atlassian's page for creating API tokens.
final apiTokenPage = Uri.https(
  'id.atlassian.com',
  '/manage-profile/security/api-tokens',
);

class LoginScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _apiToken = TextEditingController();

  @override
  void initState() {
    super.initState();
    _email.addListener(_refresh);
    _apiToken.addListener(_refresh);
    unawaited(_prefillEmail());
  }

  @override
  void dispose() {
    _email.dispose();
    _apiToken.dispose();
    super.dispose();
  }

  Future<void> _prefillEmail() async {
    final email = await ref.read(credentialStoreProvider).rememberedEmail();
    if (mounted && email != null && _email.text.isEmpty) _email.text = email;
  }

  void _refresh() => setState(() {});

  void _submit() => unawaited(
    ref
        .read(loginControllerProvider.notifier)
        .signIn(email: _email.text, apiToken: _apiToken.text),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final login = ref.watch(loginControllerProvider);
    final expired = ref.watch(sessionExpiredProvider);
    final canSubmit =
        !login.isLoading &&
        LoginController.canSubmit(_email.text, _apiToken.text);
    final error = login.error;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.loginTitle)),
      body: SafeArea(
        // A short form: a plain scrolling column, every row always built.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (expired) _Notice(l10n.errorSessionExpired),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: l10n.loginEmailLabel),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _apiToken,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(labelText: l10n.loginTokenLabel),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _loginErrorMessage(l10n, error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: canSubmit ? _submit : null,
                child: login.isLoading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.loginSignIn),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => unawaited(
                  ref.read(linkLauncherProvider).open(apiTokenPage),
                ),
                icon: const Icon(Icons.open_in_new),
                label: Text(l10n.loginCreateToken),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.loginScopesTitle,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final scope in BitbucketScope.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(scope.apiName),
                  subtitle: Text(_scopeFeature(l10n, scope)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _loginErrorMessage(AppLocalizations l10n, Object error) =>
      switch (error) {
        Unauthorized() => l10n.loginErrorWrongCredentials,
        MissingScope(:final requiredScopes) => l10n.loginErrorMissingScopes(
          requiredScopes.join(', '),
        ),
        _ => failureMessage(l10n, error, now: DateTime.now()),
      };

  static String _scopeFeature(AppLocalizations l10n, BitbucketScope scope) =>
      switch (scope) {
        BitbucketScope.readUser => l10n.scopeReadUser,
        BitbucketScope.readWorkspace => l10n.scopeReadWorkspace,
        BitbucketScope.readRepository => l10n.scopeReadRepository,
        BitbucketScope.readPullRequest => l10n.scopeReadPullRequest,
        BitbucketScope.writePullRequest => l10n.scopeWritePullRequest,
        BitbucketScope.readPipeline => l10n.scopeReadPipeline,
      };
}

class _Notice extends StatelessWidget {
  const new(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Padding(padding: const EdgeInsets.all(12), child: Text(message)),
  );
}
