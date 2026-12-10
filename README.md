<h1 align="center">
  <img src="branding/bitpocket.png" width="160" alt="BitPocket">
  <br>
  BitPocket
</h1>

<p align="center">
  Bitbucket Cloud pull requests on your Android phone: see what waits on you across workspaces, read diffs, comment inline, approve, request changes and merge. No backend, no account besides your own Bitbucket one.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter" alt="Flutter 3.50.1"/>
  <img src="https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart" alt="Dart 3.14"/>
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?logo=android" alt="Platform: Android"/>
  <img src="https://img.shields.io/badge/Bitbucket-Cloud-0052CC?logo=bitbucket" alt="Bitbucket Cloud"/>
  <img src="https://img.shields.io/badge/License-MIT-yellow" alt="License: MIT"/>
  <img src="https://img.shields.io/badge/status-early%20development-orange" alt="Status: early development"/>
</p>

---

> [!NOTE]
> BitPocket is an independent open source project. It is not affiliated with, endorsed by or supported by Atlassian. Bitbucket is a trademark of Atlassian.

## Table of contents

- [Why BitPocket](#why-bitpocket)
- [Features](#features)
- [How it works](#how-it-works)
- [Install](#install)
- [Bitbucket API token](#bitbucket-api-token)
- [Opening Bitbucket links in the app](#opening-bitbucket-links-in-the-app)
- [Getting started](#getting-started)
- [Building a release](#building-a-release)
- [Releases](#releases)
- [Architecture](#architecture)
- [Testing and code quality](#testing-and-code-quality)
- [Project status](#project-status)
- [Privacy](#privacy)
- [License](#license)

## Why BitPocket

A review often waits only because nobody is at a desk. BitPocket puts the whole review on the phone, talking straight to the Bitbucket Cloud API.

- **Review first.** The app opens on an Inbox of the pull requests waiting on you, across every workspace you belong to.
- **Direct.** The phone talks to `api.bitbucket.org` and to nothing else of ours: there is no BitPocket server, no analytics and no secret in the APK.
- **Careful with the API.** Bitbucket allows 1,000 requests an hour per user. The app asks only for what the current screen shows, shares identical requests in flight and says when the limit is reached.

Bitbucket Data Center and Server are not supported. The interface is in English and Brazilian Portuguese, following the phone.

## Features

- **Inbox.** Pull requests you review and pull requests you opened. A row shows who reviewed and how, or the build status while nobody has. Items updated since your last visit are marked and counted on the navigation bar.
- **Pull request.** Description and comments rendered from Markdown, branches, the size of the change, reviewers, linked Jira issues, activity and the build status, which opens its pipeline.
- **Review actions.** Approve, remove approval, request changes, remove the change request, decline and merge with the strategies the target branch allows.
- **Diff.** One section per file with a header that stays pinned, syntax highlighting, line numbers and each file loaded only when opened. Expand every file at once or jump to the next one.
- **Comments.** Pull request comments, inline comments by long-pressing a line, replies, resolve and unresolve. Threads made on an earlier revision are marked.
- **Repositories.** Every repository of every workspace, with search and pins.
- **Pipelines.** The latest runs of a repository, the runs of your pinned repositories in one place, the steps of a run and the log of each step, opened at its end.
- **Commits and branches.** History loaded as you scroll, branches with search, and a commit's diff with the same viewer.
- **Bitbucket links.** Links to pull requests, commits and repositories can open in the app.
- **Settings.** Your account, log out, a log export without tokens or emails, the open source licenses and the version.
- **Theme.** Material 3 in the brand's blue, light or dark, following the system or fixed in Settings.

Not in the app: creating pull requests, editing files, pull request tasks and suggestions, side-by-side diff, running or configuring Pipelines, administration, and working offline.

## How it works

```
sign in with email + API token  →  Inbox  →  pull request  →  diff and comments  →  approve or merge
```

1. You sign in with your Atlassian account email and a scoped Bitbucket API token. The app checks the token's scopes and tells you which one is missing.
2. The Inbox loads on open and on pull-to-refresh. Nothing runs in the background and nothing is stored offline.
3. A workspace or repository that fails to load is named with a retry next to the ones that did load.
4. Lists follow your own actions: an approval shows on the Inbox row, and a merged or declined pull request leaves it, without a reload.

## Install

Releases are published on [GitHub Releases](https://github.com/azevedo1z/BitPocket/releases) as `BitPocket-<version>.apk`, signed with the project's release key. Download the APK on the phone, open it and allow your browser or file manager to install apps when Android asks. Android 7.0 or later is required.

## Bitbucket API token

Create a scoped API token for Bitbucket in your [Atlassian account](https://id.atlassian.com/manage-profile/security/api-tokens). BitPocket asks for the least it needs:

| Scope | Used for |
|---|---|
| `read:user:bitbucket` | Sign in and show your name |
| `read:workspace:bitbucket` | List your workspaces |
| `read:repository:bitbucket` | Repositories, branches, commits and merge options |
| `read:pullrequest:bitbucket` | Inbox, pull requests, diffs and comments |
| `write:pullrequest:bitbucket` | Approve, request changes, decline, merge and comment |
| `read:pipeline:bitbucket` | Pipelines runs and logs |

The token is stored only in Android Keystore-backed storage on the device, and Android's automatic backup is off for the app.

## Opening Bitbucket links in the app

BitPocket can open `bitbucket.org` links to pull requests, commits and repositories. Bitbucket's domain belongs to Atlassian, so Android does not hand those links to BitPocket by itself: in the phone's settings, under Apps, BitPocket, "Open by default", add `bitbucket.org` as a supported link. A link the app has no screen for opens in a browser tab.

## Getting started

Requirements: Flutter 3.50.1 (Dart 3.14), the Android SDK and Java 17.

Generated code (models and translations) is not committed. After cloning, and whenever models or UI strings change:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

Then run the app on a device or emulator:

```bash
flutter run
```

## Building a release

Release builds are signed with a keystore kept out of the repository. Create `android/key.properties` (ignored by Git), as in Flutter's signing documentation:

```properties
storeFile=../bitpocket-release.jks
storePassword=...
keyAlias=bitpocket
keyPassword=...
```

```bash
flutter build apk --release
flutter build appbundle --release
```

Without this file the release build still works, signed with the debug key: such a build is for testing and must not be published.

> [!WARNING]
> Keep a copy of the keystore and of `key.properties`. An APK signed with another key cannot update an installed one; the app has to be uninstalled first, which signs you out.

## Releases

Releases follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html) and live on [GitHub Releases](https://github.com/azevedo1z/BitPocket/releases). Commits follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/), and both the version and the release notes are built from them.

Every push to `master` that passes [CI](.github/workflows/ci.yml) goes through its `auto-release` job, which uses [azevedo1z/auto-release](https://github.com/azevedo1z/auto-release). The commits since the last tag choose the version:

| Commit | Version |
| --- | --- |
| `type!: ...` or a `BREAKING CHANGE:` footer | major |
| `feat: ...` | minor |
| `fix: ...` or `perf: ...` | patch |
| anything else | no release |

When there is a release, the job writes the version in `pubspec.yaml`, commits `chore(release): vX.Y.Z`, pushes the tag `vX.Y.Z` and starts the [release workflow](.github/workflows/release.yml). That one builds the APK and the AAB and, when the signing secrets are set (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`), attaches the signed APK to a GitHub Release with notes grouped from the commits. Without the secrets it still builds, signed with the debug key, says so and publishes nothing.

## Architecture

```text
lib/
├── app/        The app widget, the router and the navigation shell
├── core/       HTTP, session, logging, routes, platform interfaces, theme, strings and shared widgets
└── features/   auth, inbox, repositories, pull_requests, pipelines, commits, settings
    └── <feature>/
        ├── domain/        Pure Dart models and rules, and the repository interface
        ├── data/          API models and the Bitbucket implementation
        ├── application/   Riverpod providers and controllers
        └── presentation/  Screens and widgets
```

- Every request goes through one `RequestCoordinator` per account: at most four at a time, identical requests in flight shared, a pause after a `429`, and every error mapped to a small set of failures the screens know how to show.
- The credentials are added only to requests for the API host, so a redirect to another host (a signed Pipelines log) never receives them.
- Lists ask Bitbucket only for the fields they show, and nothing is fetched before its screen needs it.
- What depends on the platform (opening links, sharing a file, reading the app version, secure storage) sits behind an interface.

## Testing and code quality

```bash
flutter analyze
flutter test --exclude-tags golden
flutter test integration_test
```

- Unit tests for the rules: the Inbox, thread placement in a diff, diff parsing, pipeline states, log chunks, link mapping.
- Data tests on a fake API that applies Bitbucket's `fields` selector, so a model cannot rely on a field the app never asks for.
- Captured responses of the real API, scrubbed of everything personal, in `test/fixtures/captured/`: the app's own code parses them, and the hand-written fixtures may not use a key Bitbucket does not send. They are refreshed with the scripts in [`tool/fixtures/`](tool/fixtures/).
- Widget tests for every screen and flow, including failure paths and the number of requests a screen may cost.
- Golden tests of the diff are tagged `golden` and left out of CI: they depend on the rasterizer of the machine that made them.
- The integration test needs a connected device or emulator.
- `very_good_analysis` with no issues.

[CI](.github/workflows/ci.yml) runs the analyzer, the tests and a debug build on every push.

## Project status

Early development (`0.x`). Distributed as an APK on GitHub Releases; Google Play is possible later. Screens and stored preferences may still change between minor versions.

## Privacy

BitPocket has no account of its own, no analytics and no server. It talks to the Bitbucket Cloud API with your token, downloads Pipelines logs from the address Bitbucket points to, and opens links you tap. Your token and email stay on the device; the exported log never contains them.

## License

[MIT](LICENSE)
