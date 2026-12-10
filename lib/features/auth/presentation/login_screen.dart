import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/core/widgets/pixel_art.dart';
import 'package:bitpocket/features/auth/application/login_controller.dart';
import 'package:bitpocket/features/auth/domain/bitbucket_scope.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  var _tokenVisible = false;
  var _scopesOpen = false;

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

  Future<void> _copy(String scope) async {
    await Clipboard.setData(ClipboardData(text: scope));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).loginScopeCopied(scope)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final login = ref.watch(loginControllerProvider);
    final expired = ref.watch(sessionExpiredProvider);
    final canSubmit =
        !login.isLoading &&
        LoginController.canSubmit(_email.text, _apiToken.text);
    final error = login.error;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Spacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Spacing.xxl),
              const Center(child: BrandMark(size: 72)),
              const SizedBox(height: Spacing.lg),
              Semantics(
                header: true,
                child: Text(
                  l10n.appTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.merge(AppFonts.wordmark),
                ),
              ),
              const SizedBox(height: Spacing.xxl),
              if (expired) NoticeCard(l10n.errorSessionExpired, inset: false),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: l10n.loginEmailLabel),
              ),
              const SizedBox(height: Spacing.md),
              TextField(
                controller: _apiToken,
                obscureText: !_tokenVisible,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: l10n.loginTokenLabel,
                  suffixIcon: IconButton(
                    tooltip: _tokenVisible
                        ? l10n.loginHideToken
                        : l10n.loginShowToken,
                    icon: Icon(
                      _tokenVisible
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                    ),
                    onPressed: () =>
                        setState(() => _tokenVisible = !_tokenVisible),
                  ),
                ),
              ),
              if (error != null)
                NoticeCard(
                  _loginErrorMessage(context, l10n, error),
                  inset: false,
                ),
              const SizedBox(height: Spacing.xl),
              FilledButton(
                onPressed: canSubmit ? _submit : null,
                child: login.isLoading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.loginSignIn),
              ),
              const SizedBox(height: Spacing.sm),
              TextButton(
                onPressed: () => unawaited(
                  ref.read(linkLauncherProvider).open(apiTokenPage),
                ),
                child: Text(l10n.loginCreateToken),
              ),
              TextButton(
                onPressed: () => setState(() => _scopesOpen = !_scopesOpen),
                child: Semantics(
                  expanded: _scopesOpen,
                  child: Text(l10n.loginScopesTitle),
                ),
              ),
              if (_scopesOpen)
                for (final scope in BitbucketScope.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(scope.apiName, style: AppFonts.code),
                    trailing: IconButton(
                      tooltip: l10n.loginCopyScope(scope.apiName),
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () => unawaited(_copy(scope.apiName)),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  String _loginErrorMessage(
    BuildContext context,
    AppLocalizations l10n,
    Object error,
  ) => switch (error) {
    Unauthorized() => l10n.loginErrorWrongCredentials,
    MissingScope(:final requiredScopes) => l10n.loginErrorMissingScopes(
      requiredScopes.join(', '),
    ),
    _ => failureMessage(l10n, error, now: currentTime(context)),
  };
}
