# GrokMeter Rename Implementation Plan

> **For agentic workers:** Use superpowers:subagent-driven-development to implement and review each task before starting its dependent task.

**Goal:** Ship GrokMeter with the authorized shared-usage changes while preserving existing GrokMeter users' authentication, preferences, and update path.

**Architecture:** Rename the public package/product, app bundle, executable, and distribution contracts. This public-name phase retained the prior internal module and persistent identities. Issue #157 subsequently renames owned modules and source paths while retaining only required compatibility contracts. The installer validates a new archive before touching either installed name, backs up displaced bundles, and restores them on failed replacement.

**Tech Stack:** Swift 6/AppKit, SwiftPM, Bash, Python unittest, GitHub Actions.

## Decisions and boundaries

- Issue: #153. Starting revision: `3649d6efe99ced1c62cd5160858298ff9f683fe0`.
- Reuse the clean isolated PR worktree; preserve unrelated root-checkout changes.
- Public name: `GrokMeter`. Preserve `com.woojin.CursorMeter`, `com.cursormeter.session`, `cursor-cookie-header`, `Application Support/CursorMeter`, and existing `CM_*` build contracts.
- The original scope deferred internal naming. Issue #157 supersedes that decision: current source/test paths and the logging subsystem now use Grok names, while actual external API/IDE contracts remain stable.
- The user confirmed both app and GitHub repository rename. Canonical repository URLs use `WoojinAhn/GrokMeter`; local checkout/worktree paths remain unchanged.
- Publish canonical GrokMeter archives only. Do not indefinitely duplicate legacy app layouts. The new installer handles old release assets during rollout. Previously copied, tag-pinned installers cannot migrate the new layout; document replacement commands and update current installation guidance.
- Do not promise preserved login-item registration merely from an unchanged bundle ID. Inspect the actual upgraded registration and report limitations.
- No paid review activation or Grok inference. Use gemini neon at design/final checkpoints and independent native reviews.

## Task 1: Public product and artifact contract

**Files:** `Package.swift`, `Scripts/package_app.sh`, `Scripts/release_artifacts.py`, `Scripts/test_release_app.py`, related `Scripts/tests/`, `Sources/GrokMeter/GrokMeterApp.swift`, `SharedUsagePresentation.swift`, `Tests/GrokMeterTests/SharedUsageUITests.swift`.

- [x] Add failing packaging assertions for GrokMeter display name, executable, and preserved bundle ID/designated requirement; update artifact fixtures to require the new layout.
- [x] Run the affected Python suites and record the naming failures.
- [x] Add the explicit GrokMeter SwiftPM public product. The initially retained testable module is renamed by #157; see the current `Package.swift` for its mapping.

- [x] Set the package script's `APP_NAME="GrokMeter"`; use `${APP_NAME}` for the three display/executable plist values while preserving the literal bundle ID and signing requirement.
- [x] Update only the app-brand tooltip/AX labels and artifact names/paths. Reject an archive whose internal bundle/executable does not match the declared GrokMeter contract.
- [x] Run affected Python tests, `swift test`, and `swift build -c release`; perform spec then quality review before the task commit.

## Task 2: Upgrade-safe installer

**Files:** `Scripts/install.sh`, `Scripts/tests/test_install.py`.

- [x] Add regression cases for no installation, legacy only, new only, both installed, unknown existing bundle identity, both running, failed termination, corrupt/missing archive or checksum, destination move failure, launch failure, custom destination, and old latest-release assets.
- [x] Run failing cases first. Mocks must model termination state, bundle identity, and failed filesystem moves rather than always reporting no process.
- [x] Prefer the exact new asset name for the selected architecture; fall back to the exact legacy name only when that new asset is absent. Derive the extracted executable from the selected asset, never from unrelated response text.
- [x] Verify executable and `CFBundleIdentifier` before installation. When installing a legacy release, retain its original app layout/path; never relabel an old signed bundle as a new one.
- [x] Limit legacy migration to the default installation directory. A custom `APP_DEST` never implies permission to alter another application directory.
- [x] Validate occupied destinations by bundle ID. Quit relevant known application processes, confirm exit with a bounded wait, and abort before replacement when they remain alive.
- [x] Stage replacement and backups on the destination filesystem. Preserve backups until the replacement is moved and launched successfully. Restore displaced bundles on failure; if restore itself fails, retain the backup and report its path.
- [x] Run the installer suite including piped-stdin invocation, inspect the diff, then obtain spec and quality review before committing.

### Design-review resolutions

Gemini neon reviewed the initial source packet. Its installer concerns are
accepted and resolved in this contract before Task 2 implementation:

- Use `APP_INSTALL_DIR` (default `/Applications`) only when `APP_DEST` is unset.
  This permits real filesystem migration tests in a temporary directory. An
  explicit destination never triggers sibling migration. A legacy fallback
  requires a `CursorMeter.app` destination and refuses installation if a
  GrokMeter sibling already exists in the default installation root.
- Parse JSON structurally with macOS JavaScript for Automation reading a
  temporary file. Select exact `assets[].name` entries and their matching
  checksum. Do not consume the shell script's stdin or require Python/Xcode.
- Reject occupied symlinks, non-bundles, and wrong identities before termination.
  Identify running replacement targets by their executable paths, not global
  process names; recheck the path before signalling a PID and bound exit waits.
- Keep same-filesystem staging separate from download cleanup. Track each
  displaced bundle. Move the failed new app aside before restoring originals,
  preventing directory nesting. Retain and print recovery paths if any restore
  fails. Handle partial displacement and launch failures explicitly.
- Exercise the installer against a real packaged archive in an isolated root,
  with HTTP and launch/failure controls bounded to the test. Use smoke-mode
  launch for real-app checks so tests never access real credentials or usage.
  Keep simulated filesystem/process cases distinct from native acceptance.

The update-checker concern was a packet coverage gap, not a demonstrated defect:
the v0.13.2 checker does not filter archive names and permits the new GitHub path.
An independent local redirect probe passed for HTTP 301 and 307; live post-rename checks also returned HTTP 200 for the old PR URL, latest-release API, and tag-pinned raw installer. The old Git remote still resolves the same main SHA. Release builds remain ad-hoc signed, so
developer-certificate continuity is not a promise of prompt-free release upgrades.

## Task 3: Distribution, documentation, and native upgrade

**Files:** `.github/workflows/test.yml`, `.github/workflows/release.yml`, `Scripts/capture-settings.sh`, README in four languages, paired security/local-signing/release guides, `docs/mockup-153.html`.

- [ ] Update workflow paths to the canonical archives and app executable; retain both architectures, all four native smoke environments, failure controls, and artifact provenance checks.
- [ ] Produce a before/after naming preview with unchanged meter/layout. Refresh only affected synthetic screenshots and inspect them for PII before staging.
- [ ] Update current install/build instructions in all four READMEs together. Explain the rename, unchanged stored identity, old-app migration, and unsupported copied legacy installer command. Preserve historical implementation records.
- [ ] Apply repository URL changes only if that scope is selected. Verify actual GitHub web/API redirects after the rename and update origin; preserve local worktree paths.
- [ ] Run full Swift/Python suites and release packaging. Install with a backup and the existing selected development signing identity; verify settings, stored data, current usage, one running app, and login-item registration without exposing credentials.
- [ ] Obtain final gemini neon review and an independent full `origin/main` integration review with exact revision coverage.

## Task 4: Authorized integration and stable release

- [ ] Update PR #151 base/title/body for the complete #147–#150/#152/#153 change. Wait for current-head CI and inspect review threads.
- [ ] Merge with an expected-head check, fetch, and verify the remote main result and main CI.
- [ ] Prepare v0.14.0 bilingual user-facing notes following v0.13.2 structure, then push its tag. Do not delete or retag existing releases.
- [ ] Verify both published archives, checksums, durable build records and four native smoke receipts against the tagged source before reporting release success.
- [ ] Replace generated notes with the curated notes only after checking the actual published asset list. Report installed local build separately from published release artifacts.
