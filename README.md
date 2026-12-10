# BitPocket

An Android app for reviewing Bitbucket Cloud pull requests from your phone: see
what waits on you across workspaces, read diffs, comment inline, approve,
request changes and merge. It also shows repositories, Pipelines, commits and
branches. Bitbucket Data Center / Server is not supported.

Status: in development, no release yet.

## Install

Releases are published on the repository's GitHub Releases page as
`BitPocket-<version>.apk`, signed with the project's release key. Download
the APK on the phone, open it and allow your browser or file manager to
install apps when Android asks. Android 7.0 or later is required.

## Opening Bitbucket links in the app

BitPocket can open `bitbucket.org` links to pull requests, commits and
repositories. Bitbucket's domain belongs to Atlassian, so Android does not
hand those links to BitPocket by itself: in the phone's settings, under
Apps, BitPocket, "Open by default", add `bitbucket.org` as a supported
link. A link the app has no screen for opens in a browser tab.

## Build

Requirements: Flutter 3.50.1 (stable, Dart 3.14.0), the version CI uses, and
an Android SDK with JDK 17.

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test --exclude-tags golden
flutter build apk --debug
```

`flutter pub get` also generates the localization classes from
`lib/core/l10n/arb/`; `build_runner` generates the models (`*.freezed.dart`,
`*.g.dart`), which are not committed.

## Bitbucket API token

BitPocket signs in with your Atlassian account email and a scoped Bitbucket
API token. It asks for the least it needs:

| Scope | Used for |
|---|---|
| `read:user:bitbucket` | Sign in and show your name |
| `read:workspace:bitbucket` | List your workspaces |
| `read:repository:bitbucket` | Repositories, branches, commits and merge options |
| `read:pullrequest:bitbucket` | Inbox, pull requests, diffs and comments |
| `write:pullrequest:bitbucket` | Approve, request changes, decline, merge and comment |
| `read:pipeline:bitbucket` | Pipelines runs and logs |

The token is stored only in Android Keystore-backed storage on the device.

## Releasing

Releases are cut by [auto-release](https://github.com/azevedo1z/auto-release).
On `master`, once CI is green, the Conventional Commits since the last tag
choose the next version: `feat:` raises the minor, `fix:` or `perf:` the
patch, a breaking change the major, and anything else releases nothing. The
job writes the version to `pubspec.yaml`, pushes the release commit and its
tag `v*`, and starts `.github/workflows/release.yml` on it. The first tag is
made by hand.

`release.yml` builds the APK and the AAB of a tag `v*` and, when the signing
secrets are set, attaches the signed APK to a GitHub Release with notes
written from the same commits. The secrets are `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`.
Without them the job still builds, signed with the debug key, says so and
publishes nothing.

Locally, a release build is signed with the release key when
`android/key.properties` exists (`storeFile`, `storePassword`, `keyAlias`,
`keyPassword`, as in Flutter's signing documentation) and with the debug key
otherwise. The keystore and `key.properties` are never committed.

The fixtures under `test/fixtures/captured/` are refreshed with the scripts
in `tool/fixtures/`.

## License

MIT, see [LICENSE](LICENSE).
