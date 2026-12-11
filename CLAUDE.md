# CLAUDE.md

**ONSET** is a mobile Twitch client (Flutter) whose goal is to **drastically cut stream latency** while keeping **every** existing feature.

> Base conventions, commands, source structure and gotchas live in **`AGENTS.md`** — read it first; it is the source of truth for how this codebase works. This file only adds what is specific to ONSET.

## Mission

- The original player is the **Twitch web player inside a `webview_flutter` WebView** (`lib/screens/channel/video/`), which sits ~8–15s behind live.
- We are adding a **native low-latency HLS player** (target ~2–4s, official-app level) as the new default, with the **WebView kept as a selectable fallback**.
- **Non-negotiable:** no feature may be removed. The chat layer (7TV/BTTV/FFZ emotes, deleted-message reveal, timeout/ban rendering, chat-delay sync, badges, autocomplete) is independent of the player and must stay untouched.

## Hard constraints

- **Platform:** Android-first (developer is on Windows). Keep all code iOS-compatible — do not use Android-only APIs without a guard.
- **iOS = the finished Android app, identical (owner's rule):** every feature, screen, animation and behaviour of the perfected Android version must exist and work the same on iOS; only what Apple forbids (installing APK updates) changes, replaced by its iOS equivalent.
- **iOS plan (owner's decision, Dec 2026):** finish the Android app first, then ship iOS on TestFlight (public link), App Store later. The owner already has an Apple Developer account; iOS builds go through GitHub Actions macOS runners (no Mac needed). Every new feature must be written so it works on both Android and iOS: shared Dart code, platform-specific parts behind a guard with an iOS path or a graceful fallback, no Android-only dependency without one. The iOS work will be: a Swift bridge for the Amazon IVS player so iOS gets the same low latency as Android, with IVS as the default engine and the Twitch web player only as the automatic fallback when IVS fails (exactly as on Android; the owner wants this from the first iOS release), PiP and background audio the iOS way, no in-app APK updater (TestFlight/App Store instead).
- **Personal use** build; not published. Twitch ToS concerns (raw HLS / ad handling) are acceptable to the user but must be isolated so a WebView fallback always works.
- The native player and Twitch-token logic must degrade gracefully: if Twitch GQL/usher changes, the app must still run via the WebView engine.

## Commands (see AGENTS.md for full list)

```bash
flutter pub get
flutter run --dart-define=CLIENT_ID=ID --dart-define=TOKEN_PROXY_URL=https://...   # NOTE: env names are UPPERCASE (constants.dart uses String.fromEnvironment('CLIENT_ID'/'TOKEN_PROXY_URL'))
flutter analyze            # run after every change — must be clean
flutter test
dart run build_runner build --delete-conflicting-outputs   # after MobX/JSON model changes
```

## Conventions (from AGENTS.md — enforced)

- Package imports only (`import 'package:onset/...'`), single quotes, trailing commas everywhere.
- Feature stores go in `lib/screens/{feature}/stores/` (e.g. the new player store). Only `lib/stores/` holds global stores.
- All API services extend `BaseApiClient` (`lib/apis/base_api_client.dart`) — the Twitch stream/token service must follow this.
- Never edit `.g.dart` files; regenerate them. Commit `.g.dart` files.
- Commits: lowercase, no prefixes, tightly scoped.

## Skills to use for this project

- **`ponytail`** (`.claude/skills/ponytail/`) — on every coding task: the smallest complete change, reuse what ONSET, Flutter or an installed package already has. In this repo it never writes `shortcut:` comments (no code comments at all) and never removes an animation.
- **`dart-flutter-patterns`** — Flutter/Dart/MobX implementation patterns.
- **`security-review`** + **`code-review`** / **`pr-review-toolkit`** — run before considering any change done.
- **`superpowers:test-driven-development`**, **`superpowers:systematic-debugging`**, **`superpowers:verification-before-completion`** — process discipline.
- **`full-output-enforcement`** — never emit truncated code or `// ...` placeholders.

## Restore / rebuild from scratch (this repo is the backup)

If the working copy is broken, restore from GitHub and rebuild:

```bash
git clone https://github.com/JLmehdi92/onset.git
cd onset
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter build apk --debug --dart-define=CLIENT_ID=<id> --dart-define=TOKEN_PROXY_URL=<https://worker-url>
```

- **Flutter version: 3.38.4** (Dart 3.10.3). Newer (3.44+) breaks `extended_text_field`/`simple_icons`; older (3.35) breaks `app_links`. Pin with the matching stable tag.
- Firebase is optional and no config is committed: without the `FIREBASE_*` `--dart-define`s the app runs with Crashlytics/Analytics/Performance off (`lib/services/telemetry.dart`); the Gradle Firebase plugins apply only when an `android/app/google-services.json` is present (git-ignored). See README.
- `android/local.properties` is git-ignored and regenerated automatically.
- Twitch `CLIENT_ID` and `TOKEN_PROXY_URL` are NOT in the repo (build-time only) — supply them via `--dart-define`.
- **No Twitch client secret is ever in the app**: logged-out viewers get an app token from the token proxy, a Cloudflare Worker (`tool/token_proxy/`, setup in its README) holding the secret of a second Twitch application nobody logs in to, used with that application's client id. The login application needs no secret at all. Never add one back as a `--dart-define` (`test/guards/no_client_secret_test.dart` fails if anything reads one).

## Two repositories: lab and public release

- **`JLmehdi92/frostyv2-lab`** is the workshop: all coding, fixes and experiments happen here (commits with `[skip ci]`, the in-app update workflow `onset-update.yml` builds from here).
- **`JLmehdi92/onset`** is the clean public original, pushed in the owner's name. Its history is NOT shared with the lab: each release is ONE commit `onset X.Y.Z: <summary>` authored `JLmehdi92 <145269358+JLmehdi92@users.noreply.github.com>`, no AI co-author lines, on top of its own history.
- A release copies the lab tree **without** `.claude/`, `AGENTS.md`, `CLAUDE.md` and `desktop/`, after a secret scan. Only when everything is perfect, and only on the owner's go.
- onsetapp.app is already indexed in Google Search Console (done by the owner); this session has no Search Console access, so SEO work relies on live search results, never invented numbers.

## Definition of done (per change)

1. `flutter analyze` clean, `flutter test` green.
2. Every pre-existing feature still works (chat/emotes/mod-actions/PiP/theater/followed streams).
3. Latency is visible in the overlay so it can be measured on a real device.
4. WebView fallback engine still launches.
