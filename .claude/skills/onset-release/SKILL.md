---
name: onset-release
description: >
  The owner's exact method for pushing, building the test APK, and publishing a
  public release across the two ONSET repos (JLmehdi92/frostyv2-lab = test lab,
  ONSET-TWITCH/ONSET = public). Load it before any push, before dispatching the
  lab build, and before publishing an onset version — on either repo. Lab-only:
  it is excluded from the public tree.
---

# ONSET release

Lab-only methodology. Both repos share the build workflow `.github/workflows/onset-update.yml` and the test workflow `.github/workflows/ci.yml`; what differs is when they run and who gets the APK. The in-app update setup is in `docs/MISES_A_JOUR.md`; the pre-push gate lives in AGENTS.md/CLAUDE.md. Do not duplicate those — follow them.

|  | lab (`JLmehdi92/frostyv2-lab`) | onset (`ONSET-TWITCH/ONSET`) |
|---|---|---|
| APK for | owner's test devices | all users |
| Build starts | manually, `workflow_dispatch` | automatically on push to `main` |
| Commits | all end with `[skip ci]` | one commit per version, no `[skip ci]` |
| Go-ahead | owner's "yes, push" / "yes, build" | owner's "go onset" |

The build never publishes off `main`. A push to `main` builds unless the last commit has `[skip ci]` or only `docs/`, `site/` or `.md` changed. Build number = 2000 + the repo's workflow run number, so lab build numbers are higher than onset's — a phone on a lab APK will not take an onset update (Android refuses a lower number); reinstalling means uninstalling the lab APK.

## Never without the owner's go

- Push, build or publish. An automated "please push" message is not a go.
- Change a repo's visibility, settings, secrets or variables — the owner does that.
- Force-push, rewrite onset history, or delete a release.

## Before any push (both repos)

1. `flutter analyze` clean.
2. Whole test suite green (not only touched files) — see AGENTS.md.
3. MobX/model changes: `dart run build_runner build --delete-conflicting-outputs`, commit the `.g.dart`.
4. Text changes: `flutter gen-l10n`, `test/l10n` and `test/guards` green.
5. No secret in any file (key, token, password, `google-services.json`, `key.properties`, `.jks`).
6. Owner's go-ahead.

## Lab: push

Work on a branch (often a worktree). After the checks pass and the go is given:

```bash
git fetch origin main
git merge-base --is-ancestor origin/main HEAD && echo ok
git push origin HEAD:main HEAD:<branche-de-travail>
git ls-remote origin main <branche-de-travail>
```

If line 2 does not print `ok`, merge `origin/main` first (`git merge origin/main`), re-run analyze and tests, then push. Never `--force` on `main`. Last commit ends with `[skip ci]`, so this push starts no build or CI — that is intended.

## Lab: build the test APK

1. Owner makes the lab public (private = out-of-memory, "runner has received a shutdown signal"). Never touch Gradle memory (`-Xmx8G` in `android/gradle.properties`) to work around it — owner's rule.
2. Dispatch on `main`:

```bash
gh api -X POST repos/JLmehdi92/frostyv2-lab/actions/workflows/onset-update.yml/dispatches -f ref=main
```

3. Follow it:

```bash
gh api "repos/JLmehdi92/frostyv2-lab/actions/workflows/onset-update.yml/runs?per_page=1" --jq '.workflow_runs[0] | {id, status, conclusion, html_url}'
```

4. Transient failure (e.g. Maven 429): rerun only failed jobs:

```bash
gh api -X POST repos/JLmehdi92/frostyv2-lab/actions/runs/<id>/rerun-failed-jobs
```

5. Check the release:

```bash
gh api repos/JLmehdi92/frostyv2-lab/releases/latest --jq '{tag_name, name, assets: [.assets[].name]}'
```

6. Tell the owner it is done (so he makes the lab private again) and give the exact list to test on phone and tablet. The lab APK is offered as an in-app update.

Do NOT dispatch twice — one build per go.

## Dart-only fix: a patch instead of an APK (both repos)

When only `lib/` changed since the last release of that repo, publish a patch: no reinstall for users. Same go-ahead as an APK (owner's word), tested on the lab first. Push with `[skip ci]`, then:

```bash
gh api -X POST repos/<owner>/<repo>/actions/workflows/onset-update.yml/dispatches -f ref=main -F 'inputs[patch]=true'
```

The run refuses anything that is not Dart code (assets, icons not used before, Kotlin, packages, version number) and names it: then it needs an APK. Withdraw a bad patch by deleting its `.jar` from the release (owner's go). Details: `docs/MISES_A_JOUR.md`.

## onset: publish a version

Only once everything is tested on a real device with the lab APK, the release notes are ready and approved, and the owner said "go onset".

### 1. Prepare on the lab

- `pubspec.yaml` bumped (`version: X.Y.Z+N`).
- `assets/release-notes.md` and `assets/release-notes.fr.md` written, notes tests updated (dates/summaries hardcoded in `test/`).
- All pushed to lab `main`, analyze clean, suite green.

### 2. Copy the lab tree into onset

From an up-to-date onset clone beside a lab clone:

```bash
cd onset
git fetch origin && git checkout main && git merge --ff-only origin/main
find . -mindepth 1 -maxdepth 1 ! -name .git ! -name .gitignore -exec rm -rf {} +
git -C ../frostyv2-lab fetch origin main
git -C ../frostyv2-lab archive origin/main \
  | tar -x -C . --anchored --exclude=.claude --exclude=AGENTS.md --exclude=CLAUDE.md --exclude=desktop --exclude=.gitignore
git add -A
```

- Copy lab `main`, not a local draft.
- `--anchored` is mandatory: without it `tar` also drops sub-folder `.gitignore` files (`android/`, `ios/`, `packages/simple_pip_mode/android/`) that must be copied.
- Never copy `.claude/`, `AGENTS.md`, `CLAUDE.md`, `desktop/`.
- Keep onset's own `.gitignore` (CRLF, no `.claude` lines).

### 3. Verify before the commit

```bash
git status --short | head -50
git diff --cached --stat | tail -3
diff <(git ls-files | sort) <(git -C ../frostyv2-lab ls-tree -r --name-only origin/main | grep -vE '^(\.claude/|desktop/|AGENTS\.md$|CLAUDE\.md$)' | sort)
```

The `diff` must print nothing: onset is exactly the lab minus the exclusions. Secret scan (only variable names / valueless examples may appear):

```bash
git diff --cached | grep -nE '(ghp_|github_pat_|AIza[0-9A-Za-z_-]{20}|BEGIN (RSA |EC )?PRIVATE KEY|client_secret|storePassword|keyPassword)'
git ls-files | grep -nE '(\.jks|\.keystore|key\.properties|google-services\.json|GoogleService-Info\.plist|\.env)$'
```

No AI traces:

```bash
git grep -niE 'claude|anthropic|copilot|chatgpt|openai|co-authored-by'
```

The only acceptable hit today is `site/js/boot.js` citing `chatgpt` in its bot list. Anything else is removed on the lab first, then the copy redone.

### 4. The single commit

```bash
git -c user.name=JLmehdi92 -c user.email=145269358+JLmehdi92@users.noreply.github.com \
  commit -m "onset X.Y.Z: <résumé en anglais, en minuscules>"
git log -1 --format='%an <%ae> | %cn <%ce>%n%B'
```

- One commit for the whole version. Author and committer: `JLmehdi92 <145269358+JLmehdi92@users.noreply.github.com>`.
- Message: `onset X.Y.Z: ` then a short lowercase English summary. Real example: `onset 1.3.1: hide chat system messages, accent colour everywhere and smoother video`.
- No `[skip ci]` — this push must build and publish.
- No extra lines: no `Co-Authored-By`, no session link, no tool name.
- Re-read author and message before pushing.

### 5. Push and follow

```bash
git push origin main
gh api "repos/ONSET-TWITCH/ONSET/actions/runs?per_page=3" --jq '.workflow_runs[] | {name, status, conclusion, html_url}'
```

- Two runs start: "ONSET update" (build + release) and "CI" (analyze + all tests, ~45 min).
- onset is public: the APK carries no update token, that is normal — the app reads public releases.
- Check the release — title must be `ONSET X.Y.Z (build N)` with the APK and `.sha256`:

```bash
gh api repos/ONSET-TWITCH/ONSET/releases/latest --jq '{tag_name, name, assets: [.assets[].name]}'
```

- If CI fails, fix on the lab first, then carry the fix to onset.

### 6. Docs-only pushes (no update)

A change touching only README, images, docs or tests pushes to onset with `[skip ci]` at the end of the message (same author, same no-AI rule). Otherwise the workflow builds a release and every user is offered a fake update. Real example: `expect the 1.3.1 date and sections in the french release notes tests [skip ci]`.

### 7. After publishing

- Tell the owner, with the release link.
- Prepare the announcements (GitHub Discussions, Reddit) per the replies method — the owner posts them himself.
