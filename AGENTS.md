# AGENTS.md

Guidance for humans and coding agents working on `uscis_test`.

## 1. Project Overview

- Independent, open-source, ad-free Flutter app for the **U.S. Naturalization Civics Test** (Android package `com.raspberryginger.uscis_test`).
- **Not affiliated with, endorsed by, or representing** U.S. Citizenship and Immigration Services (USCIS) or the U.S. government.
- See [DESIGN.md](DESIGN.md) for product design, pedagogical principles, strict-by-design grading invariants, and privacy architecture.

## 2. Git & Commit Workflow

- **Unsigned commits:** Always commit without GPG signing (`git commit --no-gpg-sign`).
- **Review before committing:** Always present the proposed commit message and wait for explicit approval before running `git commit`, giving the maintainer a chance to inspect the diff.
- **No unapproved pushes:** Never run `git push` without explicit approval.
- **Commit messages (50/72):** Use an imperative subject line of at most 50 characters (never exceeding GitHub's 72-character limit) with no trailing period, followed by a blank line and a body wrapped at 72 characters. Explain *why* the change was made rather than itemizing individual technical edits, and explicitly note any latent bugs fixed.
- **Self-contained history & docs:** Never mention private planning phases or step numbers in commit messages or durable repository files (`AGENTS.md`, `DESIGN.md`, `README.md`, code comments). Write messages and docs so any public contributor can understand them without external plans.
- **Reviewable diffs:** Keep hand-written changes small (~150–300 lines). Isolate mechanical moves, platform scaffolds, and regenerated JSON/`*.g.dart` commits separately.

## 3. Repository Layout

- `lib/main.dart` — app entrypoint.
- `lib/data/` — JSON question and officials banks (`2008.json`, `capitals.json`, `data_meta.json`, `governors.json`, `region_overrides.json`, `representatives.json`, `senators.json`, `us.json`), data models & `QuestionStorage` (`question.dart`), and generated `@JsonLiteral` output (`question.g.dart`).
- `lib/matching/` — answer grading (`answerchain.dart`, `number_normalizer.dart`, `questionchecker.dart`, `stemmer/stopwords.dart`).
- `lib/state/` — preferences and study state machines (`prefs.dart`, `learnlogic.dart`).
- `lib/services/` — platform abstractions (e.g., voice/STT/TTS, external link launching).
- `lib/screens/` — top-level screens (`mainscreen.dart`, `learnscreen.dart`, `viewscreen.dart`, `testscreen.dart`, `splashscreen.dart`).
- `lib/widgets/` — reusable UI widgets (`drawer.dart`).
- `test/` — unit, data-integrity, and widget tests.
- `tool/` — data-generator scripts (`generate_governors.dart`, `generate_senators.dart`, `generate_members.dart`) and quality/release tools (`check_complexity.dart`, `check_coverage.dart`, `extract_release_notes.dart`).
- `android/`, `.github/workflows/` — Android build, Play Store metadata (`android/app/src/main/play/`), and CI/deploy workflows.

## 4. Development, Codegen & Verification Commands

This workspace runs Flutter locally **without** an Android SDK; release `.aab` builds run on GitHub Actions (`.github/workflows/build.yml` and `.github/workflows/deploy.yml`).

```bash
# Install dependencies
flutter pub get

# Regenerate lib/data/question.g.dart after editing JSON banks
dart run build_runner build

# Check formatting (must produce zero changes)
dart format --output=none --set-exit-if-changed .

# Static analysis (must report zero issues, including infos)
flutter analyze --fatal-infos

# Check McCabe cyclomatic complexity (<= 10)
dart run tool/check_complexity.dart

# Run tests
flutter test

# Run tests with branch coverage
flutter test --coverage --branch-coverage

# Verify branch coverage floors
dart run tool/check_coverage.dart
```

## 5. Versioning Rules

- Refer to releases in docs and PRs by **semantic version (`X.Y.Z`)** only.
- Releases are driven by Git tags (`vX.Y.Z`) published as GitHub Releases on `release/X.Y` branches: CI passes `--build-name=X.Y.Z` and `--dart-define=APP_VERSION=X.Y.Z`, and sets `--build-number` from `deploy.yml`'s monotonic `github.run_number` (guarded to stay above `43`).
- Do **not** commit manual `pubspec.yaml` version bumps for routine releases, and never rename `.github/workflows/deploy.yml` without adjusting the `versionCode` floor/offset.
- See [RELEASING.md](RELEASING.md) for full release and patch-branch steps.

## 6. Copyright, License & CLA Convention

- Licensed under the **Apache License, Version 2.0** (`LICENSE`).
- `docs/contributing.md` requires the **Google CLA** (<https://cla.developers.google.com/>); contributors retain copyright to their contributions.
- Existing files carry `Copyright 2020 Google LLC` with the Apache-2.0 license header — **preserve existing copyright headers verbatim** when editing existing files.
- New source files must include the standard Apache-2.0 header with `Copyright <YYYY> Google LLC` (external contributors retain copyright to their own contributions under the CLA).
- Do not modify `LICENSE` or `docs/contributing.md` without explicit user direction.

## 7. Code Quality & Testing Standards

- **Product & privacy invariants:** Follow all strict-grading, offline-privacy, and transparency rules in [DESIGN.md](DESIGN.md).
- **Cyclomatic complexity:** Maximum McCabe complexity of **10** per function, method, or constructor in `lib/` (excluding `*.g.dart`).
- **Branch coverage:** Target **100% branch coverage** on pure logic (`lib/matching/`, `lib/state/`, and `lib/data/` models).
- **MC/DC testing:** For every compound boolean condition (`&&` / `||`), include tests demonstrating that each atomic condition independently flips the overall decision outcome.
- **Deterministic fuzzing:** Property and fuzz tests must use fixed seeds and print the RNG seed on failure so runs are reproducible.

## 8. Pre-Release Gate Checklist

Before cutting any release to the Play Store (or Production Web):

- [ ] Verify `lib/data/us.json` against <https://www.uscis.gov/citizenship/testupdates> (President, Vice President, President's party, Speaker of the House, Chief Justice, Supreme Court justice count, and any dynamic answers).
- [ ] Run `tool/generate_governors.dart`, `tool/generate_senators.dart`, and `tool/generate_members.dart`; eyeball all JSON diffs; run `dart run build_runner build`.
- [ ] Check USCIS Federal Register notices for civics test updates or 2008 sunset eligibility.
- [ ] Update release notes, store listing copy (`android/app/src/main/play/listings/en-US/`), screenshots, icons/feature graphic, and any voluntary AI-imagery credit.
- [ ] Review Play Console **Android Vitals** (crashes/ANRs) and verify **Data Safety** declarations match actual permissions and offline behavior.
- [ ] Validate concise plain-text Play Store "What's New" notes (`<= 500` chars) with `dart run tool/extract_release_notes.dart`.
- [ ] Confirm `release/X.Y` branch and `vX.Y.Z` tag follow [RELEASING.md](RELEASING.md) (do not rename `deploy.yml` without updating the `versionCode` floor).
- [ ] Verify all automated checks pass: `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, complexity `<= 10`, `flutter test --coverage --branch-coverage`, and the CI release build.
