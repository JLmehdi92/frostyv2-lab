# AGENTS.md

## Workflow

- In plan mode, interview thoroughly — ask about UI/UX, tradeoffs, and edge cases before coding
- When new code supersedes existing functionality, find and remove everything it makes redundant
- Favor parallel tool calls and subagents when tasks are independent

## Commands

```bash
flutter pub get                                                     # Install dependencies
flutter run --dart-define=CLIENT_ID=ID --dart-define=TOKEN_PROXY_URL=https://...  # Run with the Twitch client id and the token proxy
flutter analyze                                                     # Static analysis (run after changes)
flutter test                                                        # Run tests (if changes touch testable logic)
dart run build_runner build                                         # Regenerate .g.dart files (MobX/JSON models)
dart run build_runner build --delete-conflicting-outputs             # Same, but clears stale outputs
```

## Source Structure

- `lib/main.dart`, `lib/theme.dart`, `lib/constants.dart` — Entry point, theme and build-time constants
- `lib/apis/` — API services (all extend `BaseApiClient`)
- `lib/models/` — Data models (`@JsonSerializable` with `.g.dart` codegen)
- `lib/screens/{feature}/` — Feature screens with co-located `stores/` and `widgets/` subdirectories (code used by one feature lives in that feature's folder, usually `widgets/`)
- `lib/stores/` — Global stores only (e.g., `global_assets_store.dart`)
- `lib/services/` — App-level services (e.g., `cache_manager.dart`)
- `lib/widgets/` — Widgets shared by several features
- `lib/utils/` — Utility functions (general helpers in `common_utils.dart`)
- `test/` — Mirrors `lib/`; `test/guards/` holds repo-wide checks, `test/helpers/` and `test/fixtures/` shared test code
- `tool/` — Developer scripts that are not part of the app (e.g., `patch/`, which turns a new build into a Dart-only patch, `onset_logo_assets.py`, the README media generators `readme_logo.py`, `readme_logo_anim/` and `readme_shots/`), and `token_proxy/`, the Cloudflare Worker that mints logged-out app tokens for a second Twitch application, plus the owner's EventSub cleanup script (`node --test` there)
- `site/` — The landing page (onsetapp.app), static HTML/CSS/JS served by Cloudflare Pages; no build step
- `.github/assets/` — README media (animated logo, screenshots)
- `docs/` — `ARCHITECTURE.md`, the localization guide (`L10N.md`), the in-app update setup (`MISES_A_JOUR.md`) and the TestFlight one (`TESTFLIGHT.md`)

## Architecture (non-obvious bits)

- Feature stores live in `lib/screens/{feature}/stores/` — don't create new top-level store files (only `lib/stores/` holds global stores)
- All API services extend `BaseApiClient` (`lib/apis/base_api_client.dart`) — don't create standalone API classes
- MobX stores use a generated mixin pattern — see `lib/screens/settings/stores/auth_store.dart` for the canonical example

## Gotchas

- After changing MobX stores or `@JsonSerializable` models, regenerate with `dart run build_runner build`. Never edit `.g.dart` files directly. Commit `.g.dart` files to source control.
- The secure storage cleanup in `main.dart` looks unnecessary but handles an Android/iOS edge case where secure storage persists after uninstall. Don't remove it.
- Use package imports (`import 'package:onset/...'`), not relative imports
- Always include trailing commas
- Use single quotes

## Localization

- Every user-facing string (text, tooltip, screen-reader label, notification, snackbar) goes through the ARB files in `lib/l10n/` — never a literal in a widget. Read it with `context.l10n` (or `L10n.current` outside widgets)
- English (`app_en.arb`, with a description) and French (`app_fr.arb`, same key order) in the same commit, then `flutter gen-l10n`
- The French style guide, glossary, typography rules and the guards are in `docs/L10N.md` — follow it
- Run `flutter test test/l10n test/guards` and the screen's French tests after any text change

## Testing

- `flutter test` runs all tests; `flutter test test/path/to/file.dart` for a single file
- HTTP mocking: `http_mock_adapter` (`DioAdapter`) — use full URLs in `onGet`/`onPost`
- General mocking: `mocktail` (no codegen required)
- Fixtures live in `test/fixtures/` (e.g., `irc_messages.dart`, `api_responses.dart`)

## Commits

Lowercase, no prefixes (e.g., `fix landscape bottom padding in chat bottom bar`). Keep commits tightly scoped.
