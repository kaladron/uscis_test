# Releasing `uscis_test`

Releases are driven by **GitHub Releases** on `release/X.Y` branches. You do not need to bump `pubspec.yaml` on every release, and you do not need to keep a second version string in sync in Dart code.

## 1. Versioning Model

- **Version name (`X.Y.Z`):** Comes from the Git tag (`vX.Y.Z`) on the GitHub Release. CI passes it to Flutter via both `--build-name=X.Y.Z` (Android `versionName`) and `--dart-define=APP_VERSION=X.Y.Z` (in-app version shown in `mailto:` problem reports).
- **Version code (`+N`):** Comes automatically from the `Deploy to Play Store` workflow's strictly increasing `github.run_number` via `--build-number`. CI fails loudly if `github.run_number` is ever `<= 43` (the last manually published `versionCode`) to guard against accidental workflow-rename resets.
- **`pubspec.yaml`:** Holds a static default (`version: 1.1.0+43`) for local development only. Local builds without `--dart-define=APP_VERSION` report `dev` in problem-report emails.

> **Important:** Do not rename `.github/workflows/deploy.yml` without adjusting the `versionCode` floor/offset, because GitHub resets `github.run_number` per workflow file.

## 2. Pre-Release Gate

Before cutting any release, complete the **Pre-Release Gate Checklist** in [AGENTS.md](AGENTS.md).

## 3. Writing Useful "What's New" Release Notes

Google Play requires plain-text release notes of **at most 500 characters** per locale. Good notes tell learners what improved in plain language (e.g., updated officials, grading accuracy, new modes, or bug fixes) rather than listing internal refactors.

When publishing a GitHub Release:

- **Short release (<= 500 characters):** Write the plain-text summary directly as the GitHub Release body. CI uses the entire trimmed body verbatim for Play Store `android/app/src/main/play/release-notes/en-US/default.txt`.
- **Longer release (> 500 characters):** Write full contributor-facing notes as usual, and wrap the concise user-facing Play Store summary between HTML comment markers:

  ```markdown
  <!-- play-store-start -->
  Updated elected officials data, improved spoken number and name
  matching, added an officials data freshness notice and problem
  reporting, fixed a first-tap microphone permission issue, and resolved
  drawer dropdown overflow and screen-reader label bugs.
  <!-- play-store-end -->
  ```

CI extracts and validates the Play Store text with `tool/extract_release_notes.dart` and fails fast if it is empty, missing its closing marker, or exceeds 500 characters.

> **Tip:** During release prep, you can ask an LLM or coding agent to summarize `git log <previous-tag>..HEAD` into both the GitHub Release changelog and the `<= 500`-character plain-text `<!-- play-store-start -->` / `<!-- play-store-end -->` block, then review the text before publishing. This keeps CI deterministic without requiring API keys in GitHub Actions.

Validate locally before publishing:

```bash
dart run tool/extract_release_notes.dart < release_notes.md
```

## 4. Cutting a Standard Release (`X.Y.Z`)

1. Make sure `main` is green on GitHub Actions `Build`.
2. Create (or update) the release branch for the minor series and push it:

   ```bash
   git checkout -b release/X.Y main
   git push -u origin release/X.Y
   ```

3. Publish a GitHub Release targeting `release/X.Y` with tag `vX.Y.Z` and your validated release notes — either in the GitHub UI (**Releases → Draft a new release**) or via the CLI:

   ```bash
   gh release create vX.Y.Z --target release/X.Y --title "vX.Y.Z" --notes-file release_notes.md
   ```

4. Publishing the release triggers `.github/workflows/deploy.yml`, which verifies formatting, analysis, complexity, and tests, generates `android/app/src/main/play/release-notes/en-US/default.txt`, builds the signed `.aab`, and uses Gradle Play Publisher (`com.github.triplet.play`) with `ANDROID_PUBLISHER_CREDENTIALS` to publish the `.aab`, release notes, and store listing files from `android/app/src/main/play/listings/en-US/` to the Play Store **`internal`** track.
5. Install the build from Play Store **`internal`**, run your on-device smoke checks (including first-tap microphone permission, freshness notice, and `mailto:` reporting), and promote it to **both Production and Open testing** in Play Console so the active Open testing track stays in sync.

## 5. Patching an Active Release Branch (`X.Y.(Z+1)`)

When officials data or an urgent fix must ship before `main` is ready for the next minor release:

1. Land and verify the fix on `main` first (or directly on `release/X.Y` if it only applies there).
2. Cherry-pick the commit(s) onto the active `release/X.Y` branch and push:

   ```bash
   git checkout release/X.Y
   git pull --ff-only
   git cherry-pick <sha>
   git push origin release/X.Y
   ```

3. Wait for GitHub Actions `Build` to pass on `release/X.Y`.
4. Publish a new GitHub Release targeting `release/X.Y` with tag `vX.Y.(Z+1)` and user-facing notes describing the patch (e.g., *"Updated current U.S. elected officials."*). CI automatically assigns the next strictly higher `versionCode`.
5. Smoke-test on `internal` and promote to **both Production and Open testing** in Play Console so the active Open testing track stays in sync.

## 6. Ad-Hoc Internal Test Builds

To upload a test build to Play Store `internal` without creating a GitHub Release or tag, trigger **Actions → Deploy to Play Store → Run workflow** (`workflow_dispatch`) from any branch with a `version_name` (e.g., `1.2.0-rc.1`), optional `whats_new` text, and optional `publish_listing` toggle (defaults to `false`) to also sync `android/app/src/main/play/listings/en-US/`.
