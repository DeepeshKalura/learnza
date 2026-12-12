# AGENTS.md - Learnza Developer Guide

> For AI agents and developers working on this project. **NO PASSWORDS OR SECRETS in tracked files.**

Inspired by the Snowpad agent handbook, adapted to Learnza. Keep this file lean:
decisions that change often belong in `docs/`, not here.

---

## Project Overview

**Learnza** is a Flutter learning platform (courses, library/books, posts/community,
messenger, calendar, departments) backed by Firebase.

| Surface | Stack | Where |
|---|---|---|
| App | Flutter / Dart 3 (`flutter: ^3.5.3` SDK constraint in `pubspec.yaml`) | `lib/` |
| Backend data | Cloud Firestore + Realtime Database + Auth + Storage + FCM + App Check | `lib/service/`, `firestore.rules`, `storage.rules` |
| Cloud Functions | Python | `functions/` |
| Scrapers / cron / TU university ingestion | Python | `backend/` |
| Releases | semantic-release | `.releaserc.json`, `CHANGELOG.md` |

**Real test device (owner's phone):** `23128PC33I` • `LRB66POBBYLBQWGM` • android-arm64 • Android 15 (API 35).
Preferred run target: `flutter run -d LRB66POBBYLBQWGM`. Verify with `adb devices -l` first.

---

## Branch Workflow — never work on `main`

```bash
R=$(git rev-parse --show-toplevel)
git checkout -b feat/<short-description>   # or fix/<...>, docs/<...>, chore/<...>
```

- Always derive paths from git (`"$R/..."`), never hand-type an absolute repo path.
  If a file write succeeds but `git status` does not show it, you are in a twin/shadow
  tree — stop and re-derive the path.
- **Another process may be working in the main checkout.** Do not `stash`, `reset`,
  `clean`, checkout other branches, or rewrite history in a tree you did not create.
  Prefer an isolated worktree (`git worktree add -b <branch> <path> main`) and state
  which tree you are in.
- Before the first commit, confirm `git config user.email` resolves to the owner's
  global identity (`deepeshkalurs@gmail.com`, name `DeepeshKalura`). Never commit as
  a bot identity (`GitHub Action`/`opencode@local`) — it contaminates blame/history.
  If the repo has a local bot override, unset it (`git config --unset user.name` /
  `--unset user.email`) so the global one wins.
- `main` may be ahead of `origin/main` — check `git status -sb` and `git log
  origin/main..main` before assuming "in sync". Never push/reset `main` to force sync.

---

## The 50-explore process (how problems are found and fixed)

This is the owner's working loop. Simple rules, **one thing at a time**:

1. **Explore (big sub-agent first).** Spawn an explore agent per area, not 50 editors at once.
   Categories, each area gets unique ideas:
   `1. optimization` · `2. updates` (deps/SDK) · `3. explore` (weaknesses/bugs) · `4. testing`.
   Also: security/secrets, architecture, UX/accessibility, dead code.
   The goal is a list of concrete, evidence-backed problems (file:line, log, or issue #),
   never vague vibes. ~50 candidate areas over time; findings, not edits, come out of this step.
2. **Pick 7.** From the findings choose 7 solvable problems. Flag **1 of the 7 as
   "needs human review"** (product/UX/money judgment call) — recommend a decision, do not
   silently decide it. The other 6 the agent may decide and recommend itself.
3. **Plan (plan sub-agent).** A separate plan agent writes the implementation plan for the
   chosen batch: files, commits (commit-by-commit), verification per commit, risks.
   No code before the plan exists.
4. **Implement commit-by-commit** on a fresh branch, in reviewable phases. Pause at
   checkpoints if a phase is large.
5. **PR → review → merge-or-fix.** Open a PR, review the diff yourself against the
   Code Review Checklist below. No blocker → merge. Blocker → fix in a follow-up commit
   on the same branch, re-review, then merge. One PR batch at a time; do not stack
   unrelated fixes into one PR.
6. **Then GitHub issues, one at a time.** `https://github.com/DeepeshKalura/learnza/issues` —
   understand the issue first; solve only if it still makes sense with the current product.
   Too complex / needs a human decision → leave a written recommendation on the issue, do not guess.
   Obsolete/duplicated (e.g. duplicate bug reports, features since shipped) → propose closing
   with evidence, one at a time. Never bulk-close.
7. **Repeat.** Explore → pick 7 → plan → implement → PR → review → merge → next issue.

**Anti-rules:** never run 50 sub-agents editing simultaneously; never run the full test
suite to "see what happens" (see Verification); never fix hand-wavy requests
("see if there are bugs") without first producing the evidence list in step 1.

---

## Working Preferences (Owner's Taste)

- **"Implement" means code only.** Never deploy, never `firebase deploy`, never mutate
  production (Firestore/Auth/Storage data, secrets) until explicitly told to "deploy".
  Implement → owner reviews → then deploy.
- **No diagnosis without evidence** — logs, metrics, a reproduction, or code. Look at the
  actual output first; if there is none, say so instead of theorizing.
- **Separate pre-existing failures from regressions:** run the same targeted check on a
  clean tree (or note the failing file is untouched by your diff) before owning a failure.
- **Backward compatibility matters:** this app is shipped to real users' phones. A breaking
  change to a Firestore shape, route, or config needs a legacy path (dual-read/dual-write
  or a retained field) until old clients drain — flag it in the PR instead of breaking silently.
- **Migrations and seeds are separate concerns.** Firestore schema/rules changes go through
  reviewed files (`firestore.rules`, `firestore.indexes.json`); never seed/mutate prod data
  from a code change. (The former in-app `MigrationService` was dead code, deleted in
  batch 7 - any future backfill is a chunked, reviewed admin script, not shipped app code.)

---

## Verification — targeted only, never full-suite by default

The full suite is slow and mostly empty (very few tests for ~170 Dart files), so:

- **Never run the full test suite** (`flutter test` with no target, CI-style sweeps)
  unless the owner explicitly asks. Run the **one test file** you touched/added.
- **Analyze targeted:** `dart analyze <file-or-dir>` / `flutter analyze <path>` for the
  files you changed. A full `flutter analyze` is acceptable occasionally on a branch
  that touches many files — say so in the PR when you run it.
- **Use the real device when behavior matters:** `adb devices -l` then
  `flutter run -d LRB66POBBYLBQWGM`. A screenshot/log from the device beats a guess.
- **Builds:** `flutter build apk --debug` before declaring app work done (not release,
  not web unless the change is web-specific).
- **Free sources are fine** for checking library docs/APIs (pub.dev, official Flutter/Firebase
  docs). Do not paste project secrets or customer data into any external tool/search.
- State in the PR exactly which targeted checks you ran and their result. "Tests pass"
  without naming the command is not evidence.

---

## Secrets & Information Handling

1. **Never commit real credentials** — Firebase service-account keys, API keys, tokens,
   passwords, production project IDs tied to secrets, or customer/operator identities.
   Use aliases (`CUSTOMER-1`, `OPERATOR-A`) in docs/issues.
2. Known sensitive local-only paths (gitignored — keep them that way): `.env`, `secret/`,
   `keys/`, `serviceAccountKey.json` (also under `backend/` and `functions/`), `.sca/`.
   If you find one of these tracked (`git ls-files`), stop and flag it — do not "fix" by
   committing a redacted copy over it without owner review.
3. **Watch the asset trap:** `pubspec.yaml` bundles `.env` as a Flutter asset, which ships
   its contents inside the APK. Anything in `.env` is public once the app is distributed.
   Treat every value there as publishable; server-side secrets do not belong in it.
4. Runtime secrets are read from the environment/files above, never hardcoded in Dart/Python.
5. If a task needs a real value, read it locally or ask the owner — never write it back
   into a tracked file, PR body, log, or chat.

---

## Architecture Map

```
lib/
  main.dart          App entry: Firebase init → DI (locator/) → Sentry → MultiProvider (providers/)
  app_config.dart    AppConfig (env/dotenv setup) — registered in DI before use
  router/            go_router routes (app_routers.dart, app_urls.dart)
  locator/           get_it DI registration (injector.dart) + provider wiring
  providers/         ChangeNotifier providers (auth, books, posts, groups, messenger, ...)
  screen/            UI screens by feature (auth, library, messenger, post, student, ...)
  service/           FirebaseService, notifications, presence, local DB (sqflite),
                     downloads, connectivity, migration service, Cloud Functions client
  model/             Data models by domain (freezed + json_serializable)
  widget/            Reusable widgets
  utils/             logger (utils/logger.dart — `log`), theme, helpers
  l10n/              Localizations (en; see l10n.yaml)
backend/             Python: scrapers, cronjobs, TU ingestion, one-off data scripts
functions/           Python Cloud Functions (book search migrated here — see CHANGELOG)
```

Dependency direction: screens → providers → services → Firebase/models. Screens should not
call Firebase directly; add/extend a service or provider method.

### Key Flutter commands

```bash
flutter pub get
dart analyze lib/<changed-path>                 # targeted analyze
flutter test test/<specific>_test.dart          # targeted test ONLY
flutter run -d LRB66POBBYLBQWGM                  # owner's device (23128PC33I, Android 15)
flutter build apk --debug                        # verify build before "done"
flutter build web --web-renderer canvaskit       # web build (README; feedback pkg) — only if web-touched
```

### Python (backend/, functions/)

Each is its own environment (`backend/requirements.txt`, `functions/pyproject.toml` + uv).
Run the specific script/test you touched; never run scrapers against production data as a
"test". `functions/test/` and `backend/test/` hold their tests.

---

## Code Style & Taste

- **Typed models, never raw maps for data.** Every function returning structured data uses a
  model class. Dart: `@freezed`/`@JsonSerializable` models in `lib/model/<domain>/` with
  `fromJson`/`toJson` (regenerate with `build_runner` when the model changes). Never pass
  `Map<String, dynamic>` around the app.
- **3+ parameters → a params model.** Wrap them (`DoThingParams`) instead of long positional lists.
- **No inline JSON fallbacks everywhere** (`?? 'unknown'` sprinkled at parse sites): put the
  default in the model's factory/constructor.
- **Single responsibility:** one function = one job. If a block needs a comment to explain
  what it does, extract it into a named function.
- **No dead code left behind** from your change (unused imports/vars the analyzer will flag).
- Follow `analysis_options.yaml` (flutter_lints). Match the style of the surrounding file
  over inventing a new one.
- Commit messages (Conventional Commits, see `docs/CONVENTIONAL_COMMITS.md`):
  `feat:` / `fix:` / `docs:` / `chore:` / `refactor:` / `test:` + short imperative summary.

---

## GitHub Issues — how to file and work them

An issue must answer, in the tracker: **which product/surface, how urgent, how big, when.**

    Product: Learnza app · Priority: P0/P1/P2 · Effort: ≤2 / 3–5 / ≥6 dev-days
    Start: YYYY-MM-DD · Target: YYYY-MM-DD · Related: #<n>

- Body shape: plain-English problem → evidence → scope → acceptance criteria. Short sentences.
- Evidence is a screenshot path (synthetic data only), a command, or a log line — never a
  customer name, email, key, token, or internal ID.
- One epic, PR-sized children. Don't file 20 issues for one surface.
- When solving: understand first, one issue at a time (50-explore process, step 6).
  Duplicate/obsolete → propose close with evidence. Complex/human-decision → written
  recommendation on the issue, leave open.

---

## Changelog Duty

Every merged change updates the engineering record:

- `CHANGELOG.md` — newest first, dated entries (`## [YYYY-MM-DD] fix: summary`), what changed
  and how it was verified. (semantic-release also writes release entries — don't fight it;
  check `.releaserc.json` before hand-editing release sections.)
- User-visible changes: describe the outcome the reader sees, no internals (no file paths,
  table names, tokens, or other users' data) in user-facing text.

---

## Code Review Checklist (answer out loud in the PR)

- [ ] Does this move a Grafana/Sentry alert or metric? (Endpoint/metric/timeout/retry changes
      can orphan or flood alerts — if yes, say which rule and update it, don't just ship.)
- [ ] Targeted checks named and run (analyze/test/build/device) — not "full suite".
- [ ] No secrets/PII in diff, PR body, or screenshots.
- [ ] Backward compatibility: old app versions / existing Firestore docs still work, or the
      breaking risk is called out with a legacy path.
- [ ] Pre-existing failures separated from regressions caused by this diff.
- [ ] Changelog entry added; issue linked (`Closes #n` only when the PR fully closes it).
- [ ] "Needs human review" items flagged explicitly — the 1-of-7 product/UX/money call.

**PR review is "find real bugs, not style".** Flag only behavior changes that break a
realistic scenario; leave nits for follow-ups.

---

## Troubleshooting quick hits

| Symptom | First check |
|---|---|
| Build fails after `pubspec.yaml` change | `flutter pub get`, then targeted `dart analyze` on the erroring file |
| `flutter_gen` / synthetic package deprecation warning | See issue #93 — generated L10n/assets (`lib/gen/`, `lib/l10n/`) migration |
| Login "too many requests" | Issue #94 — rate limiting/backoff, not a credentials bug by default |
| Device not listed | `adb devices -l`; device must be `23128PC33I` (`LRB66POBBYLBQWGM`) |
| Firebase local rules/emulator noise | `.firebase/`, `firebase.json` — don't deploy rules to prod as a debug step |
