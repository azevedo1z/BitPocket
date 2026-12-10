import 'dart:async';

import 'package:bitpocket/app/home_shell.dart';
import 'package:bitpocket/core/auth/session.dart';
import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/routing/session_redirect.dart';
import 'package:bitpocket/core/widgets/splash_screen.dart';
import 'package:bitpocket/features/auth/presentation/login_screen.dart';
import 'package:bitpocket/features/commits/presentation/commit_screen.dart';
import 'package:bitpocket/features/inbox/presentation/inbox_screen.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_run_screen.dart';
import 'package:bitpocket/features/pipelines/presentation/pipelines_screen.dart';
import 'package:bitpocket/features/pipelines/presentation/step_log_screen.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_screen.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_screen.dart';
import 'package:bitpocket/features/repositories/presentation/repo_screen.dart';
import 'package:bitpocket/features/repositories/presentation/repositories_screen.dart';
import 'package:bitpocket/features/settings/presentation/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier<AsyncValue<Session?>>(
    ref.read(sessionProvider),
  );
  ref.listen(sessionProvider, (_, next) => session.value = next);

  final router = GoRouter(
    initialLocation: InboxRoute.path,
    refreshListenable: session,
    redirect: (context, state) {
      final location = state.uri;
      // A web address: the app was opened with a bitbucket.org link.
      if (location.hasAuthority) {
        final target = routeForBitbucketUrl(location);
        if (target != null) return target.location;
        unawaited(ref.read(linkLauncherProvider).open(location));
        return InboxRoute.path;
      }
      return sessionRedirect(
        signedIn: _signedIn(session.value),
        location: location,
      );
    },
    routes: [
      GoRoute(
        path: SplashRoute.path,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: LoginRoute.path,
        builder: (context, state) => const LoginScreen(),
      ),
      // Before the shell, so its longer path wins; outside the shell, so the
      // bottom bar is hidden.
      GoRoute(
        path: PullRequestDiffRoute.path,
        builder: (context, state) =>
            DiffScreen(route: PullRequestDiffRoute.fromState(state)),
      ),
      GoRoute(
        path: PullRequestRoute.path,
        builder: (context, state) =>
            PullRequestScreen(route: PullRequestRoute.fromState(state)),
      ),
      GoRoute(
        path: CommitRoute.path,
        builder: (context, state) =>
            CommitScreen(route: CommitRoute.fromState(state)),
      ),
      GoRoute(
        path: StepLogRoute.path,
        builder: (context, state) =>
            StepLogScreen(route: StepLogRoute.fromState(state)),
      ),
      GoRoute(
        path: PipelineRunRoute.path,
        builder: (context, state) =>
            PipelineRunScreen(route: PipelineRunRoute.fromState(state)),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          _branch(InboxRoute.path, const InboxScreen()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RepositoriesRoute.path,
                builder: (context, state) => const RepositoriesScreen(),
                routes: [
                  GoRoute(
                    path: RepoRoute.childPath,
                    builder: (context, state) =>
                        RepoScreen(route: RepoRoute.fromState(state)),
                  ),
                ],
              ),
            ],
          ),
          _branch(PipelinesRoute.path, const PipelinesScreen()),
          _branch(SettingsRoute.path, const SettingsScreen()),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

bool? _signedIn(AsyncValue<Session?> session) =>
    session.isLoading && !session.hasValue ? null : session.value != null;
